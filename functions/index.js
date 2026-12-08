/**
 * ParkConnect Cloud Functions
 * -----------------------------------------------------------------------
 * These functions power the PUBLIC side of the app: the web page a
 * visitor sees after scanning a windshield QR code. They are the only
 * code path allowed to read a user's phone number, and they never send
 * it to the client. Instead:
 *
 *   - "Call Owner"   -> sends the owner a push notification asking them
 *                       to call back. The visitor's phone number is
 *                       never requested or stored, and the owner's
 *                       number is never revealed to the browser.
 *   - "Quick Message" -> stores a short canned message and pushes it to
 *                       the owner via FCM.
 *
 * Rate limiting: a maximum of 3 call attempts per device per owner in
 * any rolling 24-hour window, enforced server-side (never trust the
 * client) using a hashed device identifier + Firestore query.
 */

const functions = require('firebase-functions');
const admin = require('firebase-admin');
const express = require('express');
const cors = require('cors');
const crypto = require('crypto');

admin.initializeApp();
const db = admin.firestore();

const app = express();
app.use(cors({ origin: true }));
app.use(express.json());

const MAX_CALLS_PER_WINDOW = 3;
const WINDOW_MS = 24 * 60 * 60 * 1000; // 24 hours

function hashDeviceId(rawId) {
  // Never store raw device identifiers; hash them so the DB holds no
  // directly re-identifiable value.
  return crypto.createHash('sha256').update(String(rawId)).digest('hex');
}

/**
 * Resolves a scanned QR id to the safe, public-facing information a
 * visitor is allowed to see. NEVER includes phone number, email, or any
 * other private field.
 */
app.get('/resolve/:qrId', async (req, res) => {
  try {
    const { qrId } = req.params;
    const lookupDoc = await db.collection('qr_lookup').doc(qrId).get();
    if (!lookupDoc.exists) {
      return res.status(404).json({ error: 'QR code not recognized.' });
    }
    const ownerId = lookupDoc.data().ownerId;
    const userDoc = await db.collection('users').doc(ownerId).get();
    if (!userDoc.exists) {
      return res.status(404).json({ error: 'Owner account not found.' });
    }
    const userData = userDoc.data();

    let session = null;
    if (userData.activeSessionId) {
      const sessionDoc = await db
        .collection('parking_sessions')
        .doc(userData.activeSessionId)
        .get();
      if (sessionDoc.exists && sessionDoc.data().status === 'active') {
        const s = sessionDoc.data();
        session = {
          vehicleLabel: s.vehicleLabel,
          startTime: s.startTime.toDate().toISOString(),
          expectedReturnTime: s.expectedReturnTime
            ? s.expectedReturnTime.toDate().toISOString()
            : null,
          location: s.location || null,
        };
      }
    }

    return res.json({
      ownerName: firstNameOnly(userData.name),
      isParkedNow: session !== null,
      session,
    });
  } catch (err) {
    functions.logger.error('resolve error', err);
    return res.status(500).json({ error: 'Something went wrong.' });
  }
});

function firstNameOnly(fullName) {
  if (!fullName) return 'the owner';
  return fullName.trim().split(' ')[0];
}

/**
 * Handles a "Call Owner" request. Rate-limited to 3 attempts per device
 * per owner per rolling 24 hours. Sends a push notification instead of
 * ever exposing the phone number.
 */
app.post('/call/:qrId', async (req, res) => {
  try {
    const { qrId } = req.params;
    const { deviceId } = req.body;
    if (!deviceId) {
      return res.status(400).json({ error: 'deviceId is required.' });
    }

    const lookupDoc = await db.collection('qr_lookup').doc(qrId).get();
    if (!lookupDoc.exists) {
      return res.status(404).json({ error: 'QR code not recognized.' });
    }
    const ownerId = lookupDoc.data().ownerId;
    const hashedDevice = hashDeviceId(deviceId);

    const windowStart = admin.firestore.Timestamp.fromMillis(
      Date.now() - WINDOW_MS
    );
    const attemptsSnap = await db
      .collection('call_attempts')
      .where('deviceId', '==', hashedDevice)
      .where('ownerId', '==', ownerId)
      .where('timestamp', '>=', windowStart)
      .get();

    if (attemptsSnap.size >= MAX_CALLS_PER_WINDOW) {
      return res.status(429).json({
        error: 'Call limit reached. Please try again later.',
        callsRemaining: 0,
      });
    }

    await db.collection('call_attempts').add({
      deviceId: hashedDevice,
      ownerId,
      timestamp: admin.firestore.Timestamp.now(),
    });

    const userDoc = await db.collection('users').doc(ownerId).get();
    const fcmToken = userDoc.data()?.fcmToken;
    if (fcmToken) {
      await admin.messaging().send({
        token: fcmToken,
        notification: {
          title: 'Someone wants to reach you',
          body: 'A visitor near your parked vehicle requested a call. Open ParkConnect to respond.',
        },
        data: { type: 'call_request', qrId },
        android: { priority: 'high' },
      });
    }

    return res.json({
      success: true,
      message: 'The owner has been notified and will call you back shortly.',
      callsRemaining: MAX_CALLS_PER_WINDOW - attemptsSnap.size - 1,
    });
  } catch (err) {
    functions.logger.error('call error', err);
    return res.status(500).json({ error: 'Something went wrong.' });
  }
});

/**
 * Sends a predefined quick message to the owner (e.g. "Please move your
 * vehicle", "You left your lights on"). Also push-notified via FCM.
 */
app.post('/message/:qrId', async (req, res) => {
  try {
    const { qrId } = req.params;
    const { message } = req.body;

    const ALLOWED_MESSAGES = [
      'Please move your vehicle, it is blocking mine.',
      'You left your lights on.',
      'Your vehicle alarm is going off.',
      'Please contact me when you get a chance.',
    ];
    if (!ALLOWED_MESSAGES.includes(message)) {
      return res.status(400).json({ error: 'Invalid message selected.' });
    }

    const lookupDoc = await db.collection('qr_lookup').doc(qrId).get();
    if (!lookupDoc.exists) {
      return res.status(404).json({ error: 'QR code not recognized.' });
    }
    const ownerId = lookupDoc.data().ownerId;

    await db.collection('messages').add({
      ownerId,
      message,
      timestamp: admin.firestore.Timestamp.now(),
    });

    const userDoc = await db.collection('users').doc(ownerId).get();
    const fcmToken = userDoc.data()?.fcmToken;
    if (fcmToken) {
      await admin.messaging().send({
        token: fcmToken,
        notification: {
          title: 'New message about your vehicle',
          body: message,
        },
        data: { type: 'quick_message', qrId },
        android: { priority: 'high' },
      });
    }

    return res.json({ success: true });
  } catch (err) {
    functions.logger.error('message error', err);
    return res.status(500).json({ error: 'Something went wrong.' });
  }
});

exports.api = functions.https.onRequest(app);

/**
 * Scheduled cleanup: purge call_attempts older than 48 hours to keep the
 * collection small (rate-limit window is only 24h, so 48h is a safe
 * buffer). Runs once a day.
 */
exports.cleanupCallAttempts = functions.pubsub
  .schedule('every 24 hours')
  .onRun(async () => {
    const cutoff = admin.firestore.Timestamp.fromMillis(
      Date.now() - 48 * 60 * 60 * 1000
    );
    const oldDocs = await db
      .collection('call_attempts')
      .where('timestamp', '<', cutoff)
      .limit(500)
      .get();

    const batch = db.batch();
    oldDocs.forEach((doc) => batch.delete(doc.ref));
    await batch.commit();
    functions.logger.info(`Cleaned up ${oldDocs.size} old call attempts.`);
    return null;
  });
