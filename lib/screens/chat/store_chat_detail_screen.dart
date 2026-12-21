import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/chat_model.dart';
import '../../services/chat_service.dart';
import '../../theme/app_theme.dart';

/// Pantalla de conversación individual compartida para el Emprendedor y los Secretarios.
///
/// Todos los integrantes autorizados del emprendimiento visualizan y responden
/// sobre exactamente la misma conversación (`chats/{chatId}`) en tiempo real.
class StoreChatDetailScreen extends StatefulWidget {
  final String chatId;
  final String adminId;
  final String clienteUid;
  final String clienteDocId;
  final String clienteNombre;
  final String clienteFotoUrl;
  final String nombreEmprendimiento;
  final String rolUsuario; // ChatRol.admin o ChatRol.secretario
  final String nombreUsuario;

  const StoreChatDetailScreen({
    super.key,
    required this.chatId,
    required this.adminId,
    required this.clienteUid,
    this.clienteDocId = '',
    required this.clienteNombre,
    this.clienteFotoUrl = '',
    this.nombreEmprendimiento = '',
    required this.rolUsuario,
    this.nombreUsuario = '',
  });

  @override
  State<StoreChatDetailScreen> createState() => _StoreChatDetailScreenState();
}

class _StoreChatDetailScreenState extends State<StoreChatDetailScreen> {
  static const Color violeta = AppTheme.violet;
  static const Color violetaGradiente = Color(0xFF8B5CF6);
  static const Color rosa = AppTheme.pink;

  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _puedeEnviar = false;
  bool _enviando = false;
  int _ultimoTotalMensajes = 0;
  String _nombreEmisorResuelto = '';

  String get _uidActual => FirebaseAuth.instance.currentUser?.uid.trim() ?? '';

  @override
  void initState() {
    super.initState();
    _nombreEmisorResuelto = widget.nombreUsuario.trim();
    _textController.addListener(() {
      final tiene = _textController.text.trim().isNotEmpty;
      if (tiene != _puedeEnviar) {
        setState(() => _puedeEnviar = tiene);
      }
    });
    _inicializar();
  }

  Future<void> _inicializar() async {
    if (_nombreEmisorResuelto.isEmpty) {
      final nombre = await ChatService.resolverNombreEmisorActual(
        rol: widget.rolUsuario,
        fallback: widget.nombreUsuario,
      );
      if (mounted) {
        setState(() => _nombreEmisorResuelto = nombre);
      }
    }
    unawaited(ChatService.marcarComoLeido(widget.chatId));
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollAlFinal({bool animado = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final destino = _scrollController.position.maxScrollExtent;
      if (animado) {
        _scrollController.animateTo(
          destino,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutQuad,
        );
      } else {
        _scrollController.jumpTo(destino);
      }
    });
  }

  Future<void> _enviarMensaje() async {
    final texto = _textController.text.trim();
    if (texto.isEmpty || _enviando) return;

    setState(() {
      _enviando = true;
      _textController.clear();
      _puedeEnviar = false;
    });

    try {
      final emisorNombre = _nombreEmisorResuelto.isNotEmpty
          ? _nombreEmisorResuelto
          : ChatRol.etiqueta(widget.rolUsuario);

      await ChatService.enviarMensaje(
        chatId: widget.chatId,
        adminId: widget.adminId,
        clienteUid: widget.clienteUid,
        contenido: texto,
        emisorRol: widget.rolUsuario,
        emisorNombre: emisorNombre,
        clienteDocId: widget.clienteDocId,
        clienteNombre: widget.clienteNombre,
        clienteFotoUrl: widget.clienteFotoUrl,
        nombreEmprendimiento: widget.nombreEmprendimiento,
      );
      _scrollAlFinal();
    } catch (e) {
      if (!mounted) return;
      _textController.text = texto;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo enviar la respuesta: $e'),
          backgroundColor: const Color(0xFFD32F2F),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _enviando = false);
      }
    }
  }

  String _iniciales(String nombre) {
    final partes = nombre.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (partes.isEmpty) return 'C';
    if (partes.length == 1) return partes.first[0].toUpperCase();
    return '${partes.first[0]}${partes[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg(context),
      appBar: AppBar(
        backgroundColor: AppTheme.surface(context),
        foregroundColor: AppTheme.textPrimary(context),
        elevation: 0,
        titleSpacing: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: AppTheme.borderOf(context)),
        ),
        title: Row(
          children: [
            _buildAvatarClienta(),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.clienteNombre.isNotEmpty
                        ? widget.clienteNombre
                        : 'Clienta',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary(context),
                    ),
                  ),
                  Text(
                    'Chat compartido · ${ChatRol.etiqueta(widget.rolUsuario)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.greenOf(context),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // Aviso sutil de conversación compartida entre emprendedor y secretarios
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            color: AppTheme.accentSoft(context),
            child: Row(
              children: [
                Icon(Icons.groups_2_outlined, size: 15, color: AppTheme.accent(context)),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'Conversación compartida en tiempo real con el emprendedor y secretarios autorizados.',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.accent(context),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Historial de mensajes
          Expanded(
            child: StreamBuilder<List<ChatMensaje>>(
              stream: ChatService.streamMensajes(widget.chatId),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: violeta,
                      strokeWidth: 2.5,
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'No se pudo cargar la conversación.',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ),
                  );
                }

                final mensajes = snapshot.data ?? const <ChatMensaje>[];

                if (mensajes.length != _ultimoTotalMensajes) {
                  final esPrimera = _ultimoTotalMensajes == 0;
                  _ultimoTotalMensajes = mensajes.length;
                  _scrollAlFinal(animado: !esPrimera);
                  if (mensajes.isNotEmpty) {
                    unawaited(ChatService.marcarComoLeido(widget.chatId));
                  }
                }

                if (mensajes.isEmpty) {
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      return SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: 16,
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: (constraints.maxHeight - 32)
                                .clamp(0.0, double.infinity),
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: AppTheme.accentSoft(context),
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    color: AppTheme.accent(context),
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Inicia la conversación con ${widget.clienteNombre}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textPrimary(context),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Los mensajes enviados aparecerán al instante en el chat de la clienta y de tu equipo.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppTheme.textMuted(context),
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                }

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  itemCount: mensajes.length,
                  itemBuilder: (context, index) {
                    final msg = mensajes[index];
                    final prev = index > 0 ? mensajes[index - 1] : null;
                    final mostrarDia = _debeMostrarSeparadorDia(
                      prev?.fecha,
                      msg.fecha,
                    );

                    return Column(
                      children: [
                        if (mostrarDia && msg.fecha != null)
                          _buildSeparadorDia(msg.fecha!),
                        _buildBurbuja(msg),
                      ],
                    );
                  },
                );
              },
            ),
          ),

          // Área de entrada de respuesta
          SafeArea(
            top: false,
            child: _buildInputArea(),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarClienta() {
    if (widget.clienteFotoUrl.trim().isNotEmpty) {
      return CircleAvatar(
        radius: 19,
        backgroundColor: const Color(0xFFEFE8FB),
        backgroundImage: NetworkImage(widget.clienteFotoUrl.trim()),
      );
    }
    return CircleAvatar(
      radius: 19,
      backgroundColor: violeta,
      child: Text(
        _iniciales(widget.clienteNombre),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  bool _debeMostrarSeparadorDia(DateTime? anterior, DateTime? actual) {
    if (actual == null) return false;
    if (anterior == null) return true;
    return anterior.year != actual.year ||
        anterior.month != actual.month ||
        anterior.day != actual.day;
  }

  Widget _buildSeparadorDia(DateTime fecha) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: AppTheme.accentSoft(context),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            ChatService.formatearEtiquetaDia(fecha),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.accent(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBurbuja(ChatMensaje msg) {
    final esDelEquipo = msg.emisorRol != ChatRol.cliente;
    final esMio = msg.esMio(_uidActual);
    final leido = esDelEquipo && msg.leidoPor.contains(widget.clienteUid);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment:
            esDelEquipo ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!esDelEquipo) ...[
            CircleAvatar(
              radius: 13,
              backgroundColor: rosa.withValues(alpha: 0.35),
              backgroundImage: widget.clienteFotoUrl.trim().isNotEmpty
                  ? NetworkImage(widget.clienteFotoUrl.trim())
                  : null,
              child: widget.clienteFotoUrl.trim().isEmpty
                  ? Text(
                      _iniciales(widget.clienteNombre),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: violeta,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.76,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                gradient: esMio
                    ? const LinearGradient(
                        colors: [violeta, violetaGradiente],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                color: esMio
                    ? null
                    : (esDelEquipo
                        ? AppTheme.accentSoft(context)
                        : AppTheme.surface(context)),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(esDelEquipo ? 18 : 4),
                  bottomRight: Radius.circular(esDelEquipo ? 4 : 18),
                ),
                border: esMio
                    ? null
                    : Border.all(
                        color: esDelEquipo
                            ? AppTheme.accent(context).withValues(alpha: 0.35)
                            : AppTheme.borderOf(context),
                        width: 1,
                      ),
                boxShadow: [
                  BoxShadow(
                    color: esMio
                        ? violeta.withValues(alpha: 0.22)
                        : AppTheme.shadowColor(context),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: esDelEquipo
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                children: [
                  if (esDelEquipo && !esMio) ...[
                    Text(
                      '${msg.emisorNombre.isNotEmpty ? msg.emisorNombre : "Equipo"} · ${ChatRol.etiqueta(msg.emisorRol)}',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.accent(context),
                      ),
                    ),
                    const SizedBox(height: 3),
                  ],
                  Text(
                    msg.contenido,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      color: esMio ? Colors.white : AppTheme.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        ChatService.formatearHora(msg.fecha),
                        style: TextStyle(
                          fontSize: 10,
                          color: esMio
                              ? Colors.white.withValues(alpha: 0.75)
                              : AppTheme.textMuted(context),
                        ),
                      ),
                      if (esDelEquipo) ...[
                        const SizedBox(width: 4),
                        Icon(
                          msg.fecha == null
                              ? Icons.schedule_rounded
                              : (leido
                                  ? Icons.done_all_rounded
                                  : Icons.done_rounded),
                          size: 13,
                          color: esMio
                              ? (leido
                                  ? const Color(0xFFB3F4E2)
                                  : Colors.white.withValues(alpha: 0.78))
                              : (leido ? AppTheme.green : AppTheme.muted),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputArea() {
    final habilitado = _puedeEnviar && !_enviando;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        border: Border(top: BorderSide(color: AppTheme.borderOf(context), width: 1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: AppTheme.surfaceAlt(context),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppTheme.borderOf(context)),
              ),
              child: TextField(
                controller: _textController,
                textInputAction: TextInputAction.send,
                maxLines: 3,
                minLines: 1,
                onSubmitted: (_) => _enviarMensaje(),
                decoration: InputDecoration(
                  hintText: 'Responder a la clienta...',
                  hintStyle: TextStyle(
                    color: AppTheme.textMuted(context),
                    fontSize: 13.5,
                  ),
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  isDense: true,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: habilitado
                  ? const LinearGradient(
                      colors: [violeta, violetaGradiente],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : LinearGradient(
                      colors: [
                        AppTheme.borderOf(context),
                        AppTheme.borderOf(context),
                      ],
                    ),
            ),
            child: Material(
              color: Colors.transparent,
              child: IconButton(
                icon: _enviando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 20),
                color: Colors.white,
                onPressed: habilitado ? _enviarMensaje : null,
                tooltip: 'Enviar respuesta',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
