import 'package:flutter_test/flutter_test.dart';
import 'package:vendix/models/chat_model.dart';
import 'package:vendix/services/chat_service.dart';

void main() {
  group('ChatService - Conversación compartida y permisos de secretarios', () {
    test('generarChatId produce un único ID determinístico por clienta y emprendimiento', () {
      final id1 = ChatService.generarChatId(
        adminId: 'Admin001_Jorman',
        clienteUid: 'uid_clienta_1',
      );
      final id2 = ChatService.generarChatId(
        adminId: ' Admin001_Jorman ',
        clienteUid: ' uid_clienta_1 ',
      );

      expect(id1, 'Admin001_Jorman_uid_clienta_1');
      expect(id1, equals(id2));
      expect(
        ChatService.generarChatId(adminId: '', clienteUid: 'uid_clienta_1'),
        isEmpty,
      );
    });

    test('esSecretarioAutorizado valida correctamente secretarios activos vs revocados', () {
      expect(
        ChatService.esSecretarioAutorizado({
          'aprobado': true,
          'estado': true,
          'estado_solicitud': 'aprobado',
        }),
        isTrue,
      );

      expect(
        ChatService.esSecretarioAutorizado({
          'aprobado': true,
          'estado': true,
          'estado_solicitud': 'renunciado',
        }),
        isFalse,
      );

      expect(
        ChatService.esSecretarioAutorizado({
          'aprobado': true,
          'estado': true,
          'estado_solicitud': 'finalizado',
        }),
        isFalse,
      );

      expect(
        ChatService.esSecretarioAutorizado({
          'aprobado': false,
          'estado': true,
          'estado_solicitud': 'pendiente',
        }),
        isFalse,
      );
    });
  });

  group('ChatConversacion y ChatMensaje - Escenario 1 clienta, 1 emprendedor y 2 secretarios', () {
    test('mantiene participantes compartidos y contadores no leídos independientes', () {
      final chat = ChatConversacion.fromMap('Admin001_uidCliente1', {
        'clienteUid': 'uidCliente1',
        'clienteDocId': 'cli001_Maria',
        'clienteNombre': 'María López',
        'clienteFotoUrl': 'https://example.com/maria.jpg',
        'adminId': 'Admin001',
        'emprendimientoId': 'Admin001',
        'administradorUid': 'uidAdmin1',
        'nombreEmprendimiento': 'Boutique Lola',
        'participantes': [
          'uidCliente1',
          'uidAdmin1',
          'uidSec1',
          'uidSec2',
        ],
        'ultimoMensaje': '¿Tienen disponible en talla M?',
        'ultimoEmisorId': 'uidCliente1',
        'ultimoEmisorNombre': 'María López',
        'ultimoEmisorRol': ChatRol.cliente,
        'noLeidosPor': {
          'uidCliente1': 0,
          'uidAdmin1': 1,
          'uidSec1': 1,
          'uidSec2': 1,
        },
      });

      expect(chat.participantes.length, 4);
      expect(chat.noLeidosPara('uidCliente1'), 0);
      expect(chat.noLeidosPara('uidAdmin1'), 1);
      expect(chat.noLeidosPara('uidSec1'), 1);
      expect(chat.noLeidosPara('uidSec2'), 1);
      expect(chat.noLeidosPara('uidExterno'), 0);
    });

    test('ChatMensaje identifica emisor y confirmaciones de lectura', () {
      final msg = ChatMensaje.fromMap('msg1', {
        'emisorId': 'uidSec1',
        'emisorNombre': 'Carlos',
        'emisorRol': ChatRol.secretario,
        'contenido': 'Sí, nos queda 1 unidad en talla M.',
        'tipo': 'texto',
        'fecha': DateTime(2026, 12, 9, 15, 30),
        'leidoPor': ['uidSec1', 'uidCliente1'],
      });

      expect(msg.esMio('uidSec1'), isTrue);
      expect(msg.esMio('uidAdmin1'), isFalse);
      expect(msg.leidoPorAlguienMas('uidSec1'), isTrue);
      expect(ChatRol.etiqueta(msg.emisorRol), 'Secretario');
      expect(ChatService.formatearHora(msg.fecha), '15:30');
    });
  });
}
