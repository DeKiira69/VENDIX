import 'dart:async';

import 'package:flutter/material.dart';

import '../../../models/chat_model.dart';
import '../../../services/chat_service.dart';
import '../../../theme/app_theme.dart';

/// Vista de conversación en tiempo real entre la clienta y su emprendimiento,
/// incrustada dentro de la pestaña "Chat" del panel `ClientChatbotSheet`.
class ClientStoreChatPanel extends StatefulWidget {
  final ContextoChatCliente? contexto;
  final bool cargandoContexto;
  final bool estaVisible;

  const ClientStoreChatPanel({
    super.key,
    required this.contexto,
    required this.cargandoContexto,
    required this.estaVisible,
  });

  @override
  State<ClientStoreChatPanel> createState() => _ClientStoreChatPanelState();
}

class _ClientStoreChatPanelState extends State<ClientStoreChatPanel> {
  static const Color violeta = Color(0xFF6C4AB6);
  static const Color violetaGradiente = Color(0xFF8B5CF6);
  static const Color rosa = Color(0xFFE9A6C8);

  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _puedeEnviar = false;
  bool _enviando = false;
  int _ultimoTotalMensajes = 0;

  @override
  void initState() {
    super.initState();
    _textController.addListener(() {
      final tiene = _textController.text.trim().isNotEmpty;
      if (tiene != _puedeEnviar) {
        setState(() => _puedeEnviar = tiene);
      }
    });
    _marcarLeidoSiCorresponde();
  }

  @override
  void didUpdateWidget(covariant ClientStoreChatPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.contexto?.chatId != oldWidget.contexto?.chatId) {
      _ultimoTotalMensajes = 0;
      _marcarLeidoSiCorresponde();
    } else if (widget.estaVisible && !oldWidget.estaVisible) {
      _marcarLeidoSiCorresponde();
    }
  }

  void _marcarLeidoSiCorresponde() {
    final ctx = widget.contexto;
    if (widget.estaVisible && ctx != null && ctx.tieneEmprendimiento) {
      unawaited(ChatService.marcarComoLeido(ctx.chatId));
    }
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
    final ctx = widget.contexto;
    final texto = _textController.text.trim();
    if (ctx == null || !ctx.tieneEmprendimiento || texto.isEmpty || _enviando) {
      return;
    }

    setState(() {
      _enviando = true;
      _textController.clear();
      _puedeEnviar = false;
    });

    try {
      await ChatService.enviarMensaje(
        chatId: ctx.chatId,
        adminId: ctx.adminId,
        clienteUid: ctx.clienteUid,
        contenido: texto,
        emisorRol: ChatRol.cliente,
        emisorNombre: ctx.clienteNombre,
        clienteDocId: ctx.clienteDocId,
        clienteNombre: ctx.clienteNombre,
        clienteFotoUrl: ctx.clienteFotoUrl,
        nombreEmprendimiento: ctx.nombreEmprendimiento,
      );
      _scrollAlFinal();
    } catch (e) {
      if (!mounted) return;
      _textController.text = texto;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo enviar el mensaje: $e'),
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

  @override
  Widget build(BuildContext context) {
    if (widget.cargandoContexto) {
      return ColoredBox(
        color: AppTheme.bg(context),
        child: _buildCentradoDesplazable(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: AppTheme.accent(context), strokeWidth: 2.5),
              const SizedBox(height: 12),
              Text(
                'Conectando con tu emprendimiento...',
                style: TextStyle(fontSize: 13, color: AppTheme.textMuted(context)),
              ),
            ],
          ),
        ),
      );
    }

    final ctx = widget.contexto;
    if (ctx == null || !ctx.tieneEmprendimiento) {
      return ColoredBox(
        color: AppTheme.bg(context),
        child: _buildCentradoDesplazable(
          Column(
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
                  Icons.storefront_outlined,
                  color: AppTheme.accent(context),
                  size: 28,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Sin emprendimiento vinculado',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary(context),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Vincula tu cuenta a un emprendimiento mediante su código o QR para chatear directamente con el equipo.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: AppTheme.textMuted(context),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        // Banner compacto informativo del emprendimiento
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: AppTheme.accentSoft(context),
            border: Border(
              bottom: BorderSide(color: AppTheme.borderOf(context), width: 1),
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.storefront_rounded, size: 16, color: AppTheme.accent(context)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Conversación directa con ${ctx.nombreEmprendimiento}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.accent(context),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.surface(context),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 7, color: AppTheme.greenOf(context)),
                    const SizedBox(width: 4),
                    Text(
                      'En vivo',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.greenOf(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Lista de mensajes en tiempo real
        Expanded(
          child: Container(
            color: AppTheme.bg(context),
            child: StreamBuilder<List<ChatMensaje>>(
              stream: ChatService.streamMensajes(ctx.chatId),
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
                        'No se pudo cargar la conversación.\nIntenta de nuevo en unos segundos.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ),
                  );
                }

                final mensajes = snapshot.data ?? const <ChatMensaje>[];

                if (mensajes.length != _ultimoTotalMensajes) {
                  final esPrimeraCarga = _ultimoTotalMensajes == 0;
                  _ultimoTotalMensajes = mensajes.length;
                  _scrollAlFinal(animado: !esPrimeraCarga);
                  if (widget.estaVisible && mensajes.isNotEmpty) {
                    unawaited(ChatService.marcarComoLeido(ctx.chatId));
                  }
                }

                if (mensajes.isEmpty) {
                  return _buildEstadoVacio(ctx.nombreEmprendimiento);
                }

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  itemCount: mensajes.length,
                  itemBuilder: (context, index) {
                    final msg = mensajes[index];
                    final prev = index > 0 ? mensajes[index - 1] : null;
                    final mostrarSeparadorDia = _debeMostrarSeparadorDia(
                      prev?.fecha,
                      msg.fecha,
                    );

                    return Column(
                      children: [
                        if (mostrarSeparadorDia && msg.fecha != null)
                          _buildSeparadorDia(msg.fecha!),
                        _buildBurbujaMensaje(msg, ctx.clienteUid),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ),

        // Área de entrada de texto inferior
        _buildInputArea(),
      ],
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

  Widget _buildCentradoDesplazable(Widget child) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 32).clamp(0.0, double.infinity),
            ),
            child: Center(child: child),
          ),
        );
      },
    );
  }

  Widget _buildEstadoVacio(String nombreTienda) {
    return _buildCentradoDesplazable(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  violeta.withValues(alpha: 0.14),
                  rosa.withValues(alpha: 0.28),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.chat_bubble_outline_rounded,
              color: violeta,
              size: 28,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '¡Hola! Escribe a $nombreTienda',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Tus mensajes llegan en tiempo real al emprendedor y su equipo autorizado.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: AppTheme.textMuted(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBurbujaMensaje(ChatMensaje msg, String clienteUid) {
    final esMio = msg.esMio(clienteUid);
    final leido = esMio && msg.leidoPorAlguienMas(clienteUid);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment:
            esMio ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!esMio) ...[
            Container(
              width: 28,
              height: 28,
              margin: const EdgeInsets.only(right: 8, bottom: 4),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [violeta, rosa],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.storefront_rounded,
                size: 15,
                color: Colors.white,
              ),
            ),
          ],
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.74,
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
                color: esMio ? null : AppTheme.surface(context),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(esMio ? 18 : 4),
                  bottomRight: Radius.circular(esMio ? 4 : 18),
                ),
                border: esMio
                    ? null
                    : Border.all(color: AppTheme.borderOf(context), width: 1),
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
                crossAxisAlignment:
                    esMio ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: [
                  if (!esMio) ...[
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
                      if (esMio) ...[
                        const SizedBox(width: 4),
                        Icon(
                          msg.fecha == null
                              ? Icons.schedule_rounded
                              : (leido
                                  ? Icons.done_all_rounded
                                  : Icons.done_rounded),
                          size: 13,
                          color: leido
                              ? const Color(0xFFB3F4E2)
                              : Colors.white.withValues(alpha: 0.78),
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
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        border: Border(
          top: BorderSide(color: AppTheme.borderOf(context), width: 1),
        ),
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
                  hintText: 'Escribe un mensaje al emprendimiento...',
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
              boxShadow: habilitado
                  ? [
                      BoxShadow(
                        color: violeta.withValues(alpha: 0.35),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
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
                tooltip: 'Enviar mensaje',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
