/**
 * Cloud Function to send push notifications to all admin devices
 * when a new order is created in Firestore.
 */

const functions = require("firebase-functions");
const admin = require("firebase-admin");
// Initialize the Firebase Admin SDK to interact with Firebase services.
admin.initializeApp();

/**
 * Triggered automatically on creation of a new document in the 'orders' collection.
 * Fetches all FCM tokens for admin users and sends a notification.
 */
exports.onNewOrder = functions.firestore
    .document('orders/{orderId}')
    .onCreate(async(snapshot, context) => {
        const orderData = snapshot.data();
        const orderId = snapshot.id;

        // Extract details from the new order
        const userName = orderData.userName || 'عميل';
        const total = orderData.total || 0;
        const itemsCount = (orderData.items || []).length;

        // Prepare the notification payload
        const title = '🧀 طلب جديد';
        const body = `من ${userName} - المبلغ: ${total} ج.م - عدد المنتجات: ${itemsCount}`;
        const data = {
            orderId: orderId,
            click_action: 'FLUTTER_NOTIFICATION_CLICK',
            type: 'new_order',
        };

        // Get all admin users' FCM tokens
        let tokens = [];
        try {
            const adminUsersSnapshot = await admin.firestore()
                .collection('users')
                .where('isAdmin', '==', true)
                .get();

            if (adminUsersSnapshot.empty) {
                functions.logger.log('No admin users found.');
                return null;
            }

            adminUsersSnapshot.forEach(doc => {
                const userTokens = doc.data().fcmTokens;
                if (userTokens && Array.isArray(userTokens)) {
                    tokens.push(...userTokens);
                }
            });

            if (tokens.length === 0) {
                functions.logger.log('No FCM tokens found for admin users.');
                return null;
            }
        } catch (error) {
            functions.logger.error('Error fetching admin tokens:', error);
            return null;
        }

        // Send the notification to all admin devices
        const message = {
            notification: { title, body },
            data: data,
            tokens: tokens,
        };

        try {
            const response = await admin.messaging().sendEachForMulticast(message);
            functions.logger.log(`✅ Notifications sent successfully. Success count: ${response.successCount}, Failure count: ${response.failureCount}`);

            // Optional: Clean up invalid tokens
            if (response.failureCount > 0) {
                const tokensToRemove = [];
                response.responses.forEach((resp, idx) => {
                    if (!resp.success) {
                        const error = resp.error;
                        functions.logger.warn(`Failure sending to token ${tokens[idx]}:`, error);
                        if (error.code === 'messaging/registration-token-not-registered') {
                            tokensToRemove.push(tokens[idx]);
                        }
                    }
                });

                // Remove invalid tokens from Firestore (optional but recommended)
                for (const token of tokensToRemove) {
                    const adminUsersSnapshot = await admin.firestore()
                        .collection('users')
                        .where('fcmTokens', 'array-contains', token)
                        .get();

                    const batch = admin.firestore().batch();
                    adminUsersSnapshot.forEach(doc => {
                        const userRef = admin.firestore().collection('users').doc(doc.id);
                        batch.update(userRef, {
                            fcmTokens: admin.firestore.FieldValue.arrayRemove(token)
                        });
                    });
                    await batch.commit();
                }
                functions.logger.log(`🧹 Cleaned up ${tokensToRemove.length} invalid tokens.`);
            }
        } catch (error) {
            functions.logger.error('❌ Error sending notifications:', error);
        }
        return null;
    });