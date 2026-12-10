import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/chat_model.dart';
import '../../services/chat_service.dart';
import '../../services/client_service.dart';
import '../../theme/app_theme.dart';
import 'store_chat_detail_screen.dart';

/// Bandeja de conversaciones en tiempo real para el Emprendedor y sus Secretarios autorizados.
///
/// Muestra todas las conversaciones de las clientas del emprendimiento activo,
/// con foto, nombre, vista previa del último mensaje, emisor, fecha y contador de no leídos.
class StoreChatsListScreen extends StatefulWidget {
  final String? adminId;
  final String rolUsuario; // ChatRol.admin o ChatRol.secretario
  final String nombreUsuario;
  final String nombreEmprendimiento;
  final bool esPestana;

  const StoreChatsListScreen({
    super.key,
    this.adminId,
    required this.rolUsuario,
    this.nombreUsuario = '',
    this.nombreEmprendimiento = '',
    this.esPestana = false,
  });

  @override
  State<StoreChatsListScreen> createState() => _StoreChatsListScreenState();
}

class _StoreChatsListScreenState extends State<StoreChatsListScreen> {
  final TextEditingController _busquedaController = TextEditingController();
  String _filtro = '';

  String get _uidActual => FirebaseAuth.instance.currentUser?.uid.trim() ?? '';

  String get _adminIdActivo {
    final param = widget.adminId?.trim() ?? '';
    if (param.isNotEmpty) return param;
    return ClientService.activeAdminId;
  }

  @override
  void dispose() {
    _busquedaController.dispose();
    super.dispose();
  }

  String _iniciales(String nombre) {
    final partes =
        nombre.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (partes.isEmpty) return 'C';
    if (partes.length == 1) return partes.first[0].toUpperCase();
    return '${partes.first[0]}${partes[1][0]}'.toUpperCase();
  }

  void _abrirConversacion(ChatConversacion chat) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StoreChatDetailScreen(
          chatId: chat.id,
          adminId: chat.adminId,
          clienteUid: chat.clienteUid,
          clienteDocId: chat.clienteDocId,
          clienteNombre: chat.clienteNombre,
          clienteFotoUrl: chat.clienteFotoUrl,
          nombreEmprendimiento: chat.nombreEmprendimiento.isNotEmpty
              ? chat.nombreEmprendimiento
              : widget.nombreEmprendimiento,
          rolUsuario: widget.rolUsuario,
          nombreUsuario: widget.nombreUsuario,
        ),
      ),
    );
  }

  Future<void> _mostrarSelectorNuevaConversacion() async {
    final adminId = _adminIdActivo;
    if (adminId.isEmpty) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Container(
          height: MediaQuery.of(sheetCtx).size.height * 0.68,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 10, bottom: 8),
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(18, 6, 18, 12),
                child: Row(
                  children: [
                    Icon(Icons.chat_outlined, color: AppTheme.violet, size: 22),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Iniciar conversación',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.dark,
                            ),
                          ),
                          Text(
                            'Selecciona una clienta vinculada con cuenta activa',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppTheme.border),
              Expanded(
                child: StreamBuilder<List<Map<String, dynamic>>>(
                  stream: ClientService.todosLosClientes(),
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting &&
                        !snap.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: AppTheme.violet,
                        ),
                      );
                    }
                    final clientes = (snap.data ?? const [])
                        .where((c) {
                          final uid =
                              (c['uid'] ?? c['firebaseUid'] ?? '').toString().trim();
                          return uid.isNotEmpty;
                        })
                        .toList();

                    if (clientes.isEmpty) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Aún no hay clientas vinculadas con cuenta en la app.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppTheme.muted),
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: clientes.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, indent: 72, color: AppTheme.border),
                      itemBuilder: (context, index) {
                        final c = clientes[index];
                        final clienteUid =
                            (c['uid'] ?? c['firebaseUid'] ?? '').toString().trim();
                        final clienteDocId = (c['id'] ?? '').toString().trim();
                        final nombre =
                            (c['nombre'] ?? 'Clienta').toString().trim();
                        final fotoUrl = (c['fotoUrl'] ?? '').toString().trim();
                        final telefono = (c['telefono'] ?? '').toString().trim();

                        return ListTile(
                          leading: fotoUrl.isNotEmpty
                              ? CircleAvatar(
                                  backgroundImage: NetworkImage(fotoUrl),
                                  backgroundColor: const Color(0xFFEFE8FB),
                                )
                              : CircleAvatar(
                                  backgroundColor: AppTheme.violet,
                                  child: Text(
                                    _iniciales(nombre),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                          title: Text(
                            nombre,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppTheme.dark,
                            ),
                          ),
                          subtitle: telefono.isNotEmpty
                              ? Text(
                                  telefono,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.muted,
                                  ),
                                )
                              : null,
                          trailing: const Icon(
                            Icons.chevron_right_rounded,
                            color: AppTheme.violet,
                          ),
                          onTap: () async {
                            Navigator.pop(sheetCtx);
                            try {
                              final chatId =
                                  await ChatService.asegurarConversacion(
                                adminId: adminId,
                                clienteUid: clienteUid,
                                clienteDocId: clienteDocId,
                                clienteNombre: nombre,
                                clienteFotoUrl: fotoUrl,
                                nombreEmprendimiento:
                                    widget.nombreEmprendimiento,
                              );
                              if (!mounted) return;
                              Navigator.push(
                                this.context,
                                MaterialPageRoute(
                                  builder: (_) => StoreChatDetailScreen(
                                    chatId: chatId,
                                    adminId: adminId,
                                    clienteUid: clienteUid,
                                    clienteDocId: clienteDocId,
                                    clienteNombre: nombre,
                                    clienteFotoUrl: fotoUrl,
                                    nombreEmprendimiento:
                                        widget.nombreEmprendimiento,
                                    rolUsuario: widget.rolUsuario,
                                    nombreUsuario: widget.nombreUsuario,
                                  ),
                                ),
                              );
                            } catch (e) {
                              if (!mounted) return;
                              ScaffoldMessenger.of(this.context).showSnackBar(
                                SnackBar(
                                  content: Text('No se pudo abrir el chat: $e'),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.esPestana,
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.dark,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Mensajes de Clientas',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: AppTheme.dark,
              ),
            ),
            if (widget.nombreEmprendimiento.trim().isNotEmpty)
              Text(
                widget.nombreEmprendimiento.trim(),
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppTheme.violet,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _mostrarSelectorNuevaConversacion,
            icon: const Icon(Icons.edit_square, color: AppTheme.violet),
            tooltip: 'Nuevo chat con clienta',
          ),
        ],
      ),
      body: Column(
        children: [
          // Buscador
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: TextField(
              controller: _busquedaController,
              onChanged: (v) => setState(() => _filtro = v.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Buscar clienta o mensaje...',
                hintStyle: const TextStyle(fontSize: 13.5, color: AppTheme.muted),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppTheme.violet,
                  size: 20,
                ),
                suffixIcon: _filtro.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _busquedaController.clear();
                          setState(() => _filtro = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: const Color(0xFFF5F1FA),
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide:
                      const BorderSide(color: AppTheme.violet, width: 1.2),
                ),
              ),
            ),
          ),
          const Divider(height: 1, color: AppTheme.border),

          // Lista de conversaciones en tiempo real
          Expanded(
            child: ValueListenableBuilder<int>(
              valueListenable: ClientService.sessionVersion,
              builder: (context, _, _) {
                final idTienda = _adminIdActivo;
                if (idTienda.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No se encontró un emprendimiento activo en tu sesión.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.muted),
                      ),
                    ),
                  );
                }

                return StreamBuilder<List<ChatConversacion>>(
                  stream: ChatService.streamConversacionesEmprendimiento(idTienda),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting &&
                        !snapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: AppTheme.violet,
                        ),
                      );
                    }

                    if (snapshot.hasError) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'No se pudieron cargar las conversaciones.\nVerifica tu conexión o permisos.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey.shade600),
                          ),
                        ),
                      );
                    }

                    final todas = snapshot.data ?? const <ChatConversacion>[];
                    final filtradas = _filtro.isEmpty
                        ? todas
                        : todas.where((c) {
                            return c.clienteNombre
                                    .toLowerCase()
                                    .contains(_filtro) ||
                                c.ultimoMensaje
                                    .toLowerCase()
                                    .contains(_filtro);
                          }).toList();

                    if (filtradas.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 68,
                                height: 68,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFE8FB),
                                  borderRadius: BorderRadius.circular(22),
                                ),
                                child: const Icon(
                                  Icons.forum_outlined,
                                  color: AppTheme.violet,
                                  size: 32,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                _filtro.isEmpty
                                    ? 'Sin conversaciones todavía'
                                    : 'No hay resultados para "$_filtro"',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.dark,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Cuando una clienta escriba desde su panel de Chat, la conversación aparecerá aquí en tiempo real para ti y tu equipo.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AppTheme.muted,
                                  height: 1.4,
                                ),
                              ),
                              if (_filtro.isEmpty) ...[
                                const SizedBox(height: 16),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppTheme.violet,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  onPressed: _mostrarSelectorNuevaConversacion,
                                  icon: const Icon(Icons.add_comment_outlined, size: 18),
                                  label: const Text('Escribir a una clienta'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: filtradas.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        return _buildChatTile(filtradas[index]);
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatTile(ChatConversacion chat) {
    final noLeidos = chat.noLeidosPara(_uidActual);
    final tieneNoLeidos = noLeidos > 0;

    String prefijoEmisor = '';
    if (chat.ultimoMensaje.isNotEmpty) {
      if (chat.ultimoEmisorId == _uidActual) {
        prefijoEmisor = 'Tú: ';
      } else if (chat.ultimoEmisorRol == ChatRol.cliente) {
        prefijoEmisor = '';
      } else if (chat.ultimoEmisorNombre.isNotEmpty) {
        prefijoEmisor = '${chat.ultimoEmisorNombre}: ';
      }
    }

    final preview = chat.ultimoMensaje.isNotEmpty
        ? '$prefijoEmisor${chat.ultimoMensaje}'
        : 'Conversación iniciada';

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _abrirConversacion(chat),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: tieneNoLeidos
                  ? AppTheme.violet.withValues(alpha: 0.45)
                  : AppTheme.border,
              width: tieneNoLeidos ? 1.3 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              // Foto o iniciales de la clienta
              chat.clienteFotoUrl.isNotEmpty
                  ? CircleAvatar(
                      radius: 24,
                      backgroundColor: const Color(0xFFEFE8FB),
                      backgroundImage: NetworkImage(chat.clienteFotoUrl),
                    )
                  : Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [AppTheme.violet, AppTheme.pink],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _iniciales(chat.clienteNombre),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
              const SizedBox(width: 12),

              // Nombre + último mensaje
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            chat.clienteNombre.isNotEmpty
                                ? chat.clienteNombre
                                : 'Clienta',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: tieneNoLeidos
                                  ? FontWeight.w800
                                  : FontWeight.bold,
                              color: AppTheme.dark,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          ChatService.formatearFechaLista(
                            chat.ultimaActualizacion ?? chat.creadoEn,
                          ),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: tieneNoLeidos
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: tieneNoLeidos
                                ? AppTheme.violet
                                : AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: tieneNoLeidos
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: tieneNoLeidos
                                  ? AppTheme.dark
                                  : AppTheme.muted,
                            ),
                          ),
                        ),
                        if (tieneNoLeidos) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            constraints: const BoxConstraints(
                              minWidth: 22,
                              minHeight: 22,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [AppTheme.violet, Color(0xFF9A69C6)],
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              noLeidos > 99 ? '99+' : '$noLeidos',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
