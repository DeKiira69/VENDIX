const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const { logger } = require("firebase-functions");
const admin = require("firebase-admin");

admin.initializeApp();
const db = admin.firestore();

/**
 * Determina si un documento de la colección `secretarios` corresponde
 * a un secretario activo y autorizado del emprendimiento.
 */
function esSecretarioAutorizado(data) {
  if (!data) return false;
  const estSol = String(data.estado_solicitud || "").trim().toLowerCase();
  if (["finalizado", "renunciado", "rechazado"].includes(estSol)) {
    return false;
  }
  const estStr = String(data.estado || "").trim().toLowerCase();
  return (
    data.aprobado === true &&
    (data.estado === true || estStr === "activo" || estStr === "aprobado")
  );
}

/**
 * Recopila todos los tokens FCM registrados para una lista de UIDs de usuario.
 * Soporta múltiples dispositivos por usuario desde `usuarios/{uid}/fcmTokens`
 * y/o el arreglo `usuarios/{uid}.fcmTokens`.
 */
async function obtenerTokensDestinatarios(uids, excluirToken = "") {
  const tokenRefs = [];
  const tokensUnicos = new Set();

  for (const uid of uids) {
    if (!uid) continue;

    // 1. Subcolección usuarios/{uid}/dispositivos/{token} (estructura existente de Vendix)
    const dispSnap = await db
      .collection("usuarios")
      .doc(uid)
      .collection("dispositivos")
      .get();

    for (const doc of dispSnap.docs) {
      const token = String(doc.data()?.token || doc.id || "").trim();
      if (token && token !== excluirToken && !tokensUnicos.has(token)) {
        tokensUnicos.add(token);
        tokenRefs.push({ token, ref: doc.ref, isSubdoc: true, uid });
      }
    }

    // 2. Subcolección opcional usuarios/{uid}/fcmTokens/{tokenId}
    const subSnap = await db
      .collection("usuarios")
      .doc(uid)
      .collection("fcmTokens")
      .get();

    for (const doc of subSnap.docs) {
      const token = String(doc.data()?.token || doc.id || "").trim();
      if (token && token !== excluirToken && !tokensUnicos.has(token)) {
        tokensUnicos.add(token);
        tokenRefs.push({ token, ref: doc.ref, isSubdoc: true, uid });
      }
    }

    // 2. Campo opcional arreglo usuarios/{uid}.fcmTokens
    const userDoc = await db.collection("usuarios").doc(uid).get();
    const arr = userDoc.data()?.fcmTokens;
    if (Array.isArray(arr)) {
      for (const raw of arr) {
        const token = String(raw || "").trim();
        if (token && token !== excluirToken && !tokensUnicos.has(token)) {
          tokensUnicos.add(token);
          tokenRefs.push({ token, ref: userDoc.ref, isSubdoc: false, uid });
        }
      }
    }
  }

  return tokenRefs;
}

/**
 * Cloud Function disparada al crearse un nuevo mensaje en `chats/{chatId}/mensajes/{mensajeId}`.
 *
 * - Si escribe la clienta -> notifica al emprendedor y a todos los secretarios autorizados.
 * - Si responde el emprendedor o un secretario -> notifica a la clienta.
 * - Nunca notifica al emisor ni al dispositivo que envió el mensaje.
 * - Limpia automáticamente los tokens FCM expirados o inválidos.
 */
exports.notificarNuevoMensajeChat = onDocumentCreated(
  "chats/{chatId}/mensajes/{mensajeId}",
  async (event) => {
    const snap = event.data;
    if (!snap) return;

    const mensaje = snap.data();
    const { chatId } = event.params;

    const emisorId = String(mensaje.emisorId || "").trim();
    const emisorRol = String(mensaje.emisorRol || "cliente").trim();
    const emisorNombre = String(mensaje.emisorNombre || "").trim();
    const contenido = String(mensaje.contenido || "").trim();
    const excluirToken = String(mensaje.emisorDeviceToken || "").trim();

    if (!contenido || !emisorId) return;

    const chatDoc = await db.collection("chats").doc(chatId).get();
    if (!chatDoc.exists) return;

    const chat = chatDoc.data() || {};
    const adminId = String(chat.adminId || chat.emprendimientoId || "").trim();
    const administradorUid = String(chat.administradorUid || "").trim();
    const clienteUid = String(chat.clienteUid || "").trim();
    const nombreEmprendimiento =
      String(chat.nombreEmprendimiento || "Tu emprendimiento").trim();

    const destinatarioUids = new Set();

    if (emisorRol === "cliente") {
      if (administradorUid && administradorUid !== emisorId) {
        destinatarioUids.add(administradorUid);
      }

      if (adminId) {
        const secSnap = await db
          .collection("secretarios")
          .where("adminId", "==", adminId)
          .get();

        for (const doc of secSnap.docs) {
          const d = doc.data();
          if (!esSecretarioAutorizado(d)) continue;
          const uid = String(
            d.uid || d.clienteId || d.firebaseUid || ""
          ).trim();
          if (uid && uid !== emisorId) {
            destinatarioUids.add(uid);
          }
        }
      }
    } else {
      if (clienteUid && clienteUid !== emisorId) {
        destinatarioUids.add(clienteUid);
      }
    }

    if (destinatarioUids.size === 0) return;

    const tokenEntries = await obtenerTokensDestinatarios(
      Array.from(destinatarioUids),
      excluirToken
    );

    if (tokenEntries.length === 0) {
      logger.info("Sin tokens FCM registrados para destinatarios del chat", {
        chatId,
        destinatarios: Array.from(destinatarioUids),
      });
      return;
    }

    const titulo =
      emisorRol === "cliente"
        ? `Nuevo mensaje de ${emisorNombre || "una clienta"}`
        : `Nuevo mensaje de ${nombreEmprendimiento}`;
    const cuerpo =
      contenido.length > 140 ? `${contenido.substring(0, 137)}...` : contenido;

    const tokens = tokenEntries.map((e) => e.token);

    const response = await admin.messaging().sendEachForMulticast({
      tokens,
      notification: {
        title: titulo,
        body: cuerpo,
      },
      data: {
        tipo: "chat_mensaje",
        chatId,
        adminId,
        clienteUid,
        emisorId,
        emisorRol,
        emisorNombre,
      },
      android: {
        priority: "high",
        notification: {
          channelId: "vendix_chat",
          clickAction: "FLUTTER_NOTIFICATION_CLICK",
        },
      },
      apns: {
        payload: {
          aps: {
            sound: "default",
          },
        },
      },
    });

    // Limpiar tokens inválidos o no registrados
    const limpiezas = [];
    response.responses.forEach((res, idx) => {
      if (res.success) return;
      const code = res.error?.code || "";
      if (
        code === "messaging/registration-token-not-registered" ||
        code === "messaging/invalid-registration-token"
      ) {
        const entry = tokenEntries[idx];
        if (entry.isSubdoc) {
          limpiezas.push(entry.ref.delete());
        } else {
          limpiezas.push(
            entry.ref.update({
              fcmTokens: admin.firestore.FieldValue.arrayRemove(entry.token),
            })
          );
        }
      }
    });

    if (limpiezas.length > 0) {
      await Promise.allSettled(limpiezas);
    }

    logger.info("Notificaciones FCM de chat procesadas", {
      chatId,
      enviadas: response.successCount,
      fallidas: response.failureCount,
    });
  }
);
