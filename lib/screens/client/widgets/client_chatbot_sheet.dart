import 'package:flutter/material.dart';
import '../../../models/chat_model.dart';
import '../../../services/chat_service.dart';
import '../../../services/client_service.dart';
import '../../../services/gemini_service.dart';
import '../../../theme/app_theme.dart';
import 'client_store_chat_panel.dart';

/// Modelo de datos para los mensajes del chat
class ChatMessageMock {
  final String text;
  final bool isUser;
  final String time;

  const ChatMessageMock({
    required this.text,
    required this.isUser,
    required this.time,
  });
}

/// Botón Flotante (FAB) estilizado para abrir el Asistente Virtual y el Chat con el emprendimiento
class ClientChatbotFAB extends StatefulWidget {
  const ClientChatbotFAB({super.key});

  static const Color violetaPrincipal = Color(0xFF6C4AB6);
  static const Color violetaClaro = Color(0xFF9A69C6);

  @override
  State<ClientChatbotFAB> createState() => _ClientChatbotFABState();
}

class _ClientChatbotFABState extends State<ClientChatbotFAB> {
  Future<ContextoChatCliente?>? _contextoChatFuture;

  @override
  void initState() {
    super.initState();
    _contextoChatFuture = ChatService.resolverContextoChatCliente();
    ClientService.sessionVersion.addListener(_onSesionCambio);
  }

  @override
  void dispose() {
    ClientService.sessionVersion.removeListener(_onSesionCambio);
    super.dispose();
  }

  void _onSesionCambio() {
    if (!mounted) return;
    setState(() {
      _contextoChatFuture = ChatService.resolverContextoChatCliente();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ContextoChatCliente?>(
      future: _contextoChatFuture,
      builder: (context, ctxSnap) {
        final chatId = ctxSnap.data?.chatId ?? '';
        return StreamBuilder<int>(
          stream: chatId.isNotEmpty
              ? ChatService.streamNoLeidosCliente(chatId)
              : Stream.value(0),
          builder: (context, unreadSnap) {
            final noLeidos = unreadSnap.data ?? 0;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(30),
                    gradient: const LinearGradient(
                      colors: [
                        ClientChatbotFAB.violetaPrincipal,
                        ClientChatbotFAB.violetaClaro,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: ClientChatbotFAB.violetaPrincipal
                            .withValues(alpha: 0.38),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(30),
                      onTap: () => ClientChatbotSheet.show(
                        context,
                        initialTab: noLeidos > 0 ? 1 : 0,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.auto_awesome_rounded,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                                Positioned(
                                  right: -1,
                                  top: -1,
                                  child: Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF15966B),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              'Asistente Vendix',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (noLeidos > 0)
                  Positioned(
                    top: -6,
                    right: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 20,
                        minHeight: 20,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE03E7D),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white, width: 1.8),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        noLeidos > 99 ? '99+' : '$noLeidos',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

/// Bottom Sheet modal interactivo del Chatbot conectado a Gemini y Firebase,
/// con pestaña integrada de Chat en tiempo real con el emprendimiento.
class ClientChatbotSheet extends StatefulWidget {
  /// 0 = Asistente Vendix (Gemini AI), 1 = Chat con el emprendimiento
  final int initialTab;

  const ClientChatbotSheet({
    super.key,
    this.initialTab = 0,
  });

  /// Abre el modal con las dimensiones y diseño solicitados
  static Future<void> show(
    BuildContext context, {
    int initialTab = 0,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (_) => ClientChatbotSheet(initialTab: initialTab),
    );
  }

  @override
  State<ClientChatbotSheet> createState() => _ClientChatbotSheetState();
}

class _ClientChatbotSheetState extends State<ClientChatbotSheet> {
  static const Color violeta = Color(0xFF6C4AB6);
  static const Color violetaGradiente = Color(0xFF8B5CF6);
  static const Color rosa = Color(0xFFE9A6C8);

  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _puedeEnviar = false;
  bool _escribiendoBot = false;
  ContextoClienteChatbot _contexto = ContextoClienteChatbot.vacio();

  // Estado para alternar entre Asistente Vendix (0) y Chat con el emprendimiento (1)
  int _tabActual = 0;
  ContextoChatCliente? _contextoChat;
  bool _cargandoContextoChat = true;

  /// Historial de mensajes en memoria durante la sesión del chat
  final List<ChatMessageMock> _mensajes = [
    const ChatMessageMock(
      text: '¡Hola! 👋 Soy tu Asistente de Compras en Vivo Vendix.\n\nEstoy conectando con tu cuenta de Firebase para poder responderte con información actualizada...',
      isUser: false,
      time: 'Ahora',
    ),
  ];

  /// Sugerencias rápidas (Chips) actualizadas: sin medios de pago, con ubicación
  final List<String> _sugerencias = [
    '💰 ¿Cuál es mi saldo?',
    '📍 ¿Dónde se encuentran?',
    '🛍️ ¿Cómo apartar en Live?',
    '📦 Mis prendas apartadas',
  ];

  @override
  void initState() {
    super.initState();
    _tabActual = widget.initialTab == 1 ? 1 : 0;
    _textController.addListener(() {
      final tieneTexto = _textController.text.trim().isNotEmpty;
      if (tieneTexto != _puedeEnviar) {
        setState(() => _puedeEnviar = tieneTexto);
      }
    });

    _cargarContextoFirebase();
    _cargarContextoChat();
  }

  Future<void> _cargarContextoChat() async {
    final ctx = await ChatService.resolverContextoChatCliente();
    if (!mounted) return;
    setState(() {
      _contextoChat = ctx;
      _cargandoContextoChat = false;
    });
  }

  /// Carga en tiempo real los datos del cliente desde Firebase
  Future<void> _cargarContextoFirebase() async {
    final ctx = await GeminiService.obtenerContextoCliente();
    if (!mounted) return;

    setState(() {
      _contexto = ctx;
      _mensajes.clear();

      final primerNombre = ctx.nombre.trim().split(RegExp(r'\s+')).first;
      final saludo = primerNombre.isNotEmpty ? primerNombre : 'Cliente';

      _mensajes.add(
        ChatMessageMock(
          text: '¡Hola, $saludo! 👋 Soy tu Asistente Vendix de compras en vivo.\n\nEstoy conectado a tu cuenta de Firebase. Puedes consultarme por tu saldo pendiente, tus prendas apartadas o dónde queda nuestra tienda física 🛍️✨.',
          isUser: false,
          time: 'Ahora',
        ),
      );
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _enviarMensaje([String? textoOpcional]) async {
    final texto = (textoOpcional ?? _textController.text).trim();
    if (texto.isEmpty || _escribiendoBot) return;

    final ahora = DateTime.now();
    final hora = '${ahora.hour.toString().padLeft(2, '0')}:${ahora.minute.toString().padLeft(2, '0')}';

    setState(() {
      _mensajes.add(
        ChatMessageMock(
          text: texto,
          isUser: true,
          time: hora,
        ),
      );
      _escribiendoBot = true;
      if (textoOpcional == null) {
        _textController.clear();
        _puedeEnviar = false;
      }
    });

    _scrollAlFinal();

    try {
      // Consulta con Firebase + Gemini API
      final respuesta = await GeminiService.enviarMensaje(
        mensaje: texto,
        contexto: _contexto,
      );

      if (!mounted) return;
      final ahoraResp = DateTime.now();
      final horaResp = '${ahoraResp.hour.toString().padLeft(2, '0')}:${ahoraResp.minute.toString().padLeft(2, '0')}';

      setState(() {
        _escribiendoBot = false;
        _mensajes.add(
          ChatMessageMock(
            text: respuesta,
            isUser: false,
            time: horaResp,
          ),
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _escribiendoBot = false;
        _mensajes.add(
          const ChatMessageMock(
            text: 'Ocurrió un inconveniente temporal al consultar. Por favor intenta de nuevo en unos instantes.',
            isUser: false,
            time: 'Ahora',
          ),
        );
      });
    }

    _scrollAlFinal();
  }

  void _scrollAlFinal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutQuad,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final alturaDeseada = mediaQuery.size.height * 0.78;
    final paddingTeclado = mediaQuery.viewInsets.bottom;

    return Container(
      height: alturaDeseada,
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(32),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 28,
            offset: Offset(0, -6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        child: Scaffold(
          backgroundColor: AppTheme.surface(context),
          resizeToAvoidBottomInset: false,
          body: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(bottom: paddingTeclado),
              child: Column(
                children: [
                  // 1. Barra de arrastre (Drag handle)
                  _buildDragHandle(),

                  // 2. Header moderno y limpio con selector Asistente Vendix | Chat
                  _buildHeader(context),

                  Divider(height: 1, thickness: 1, color: AppTheme.borderOf(context)),

                  // 3. Contenido según la pestaña activa (preserva el estado de Gemini y Chat)
                  Expanded(
                    child: IndexedStack(
                      index: _tabActual,
                      children: [
                        // Pestaña 0: Asistente Vendix (Gemini AI) intacto
                        Column(
                          children: [
                            Expanded(
                              child: Container(
                                color: AppTheme.bg(context),
                                child: ListView.builder(
                                  controller: _scrollController,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 16,
                                  ),
                                  itemCount: _mensajes.length +
                                      (_escribiendoBot ? 1 : 0),
                                  itemBuilder: (context, index) {
                                    if (index == _mensajes.length &&
                                        _escribiendoBot) {
                                      return _buildBurbujaPensando();
                                    }
                                    final mensaje = _mensajes[index];
                                    return _buildBurbuja(mensaje);
                                  },
                                ),
                              ),
                            ),
                            _buildSugerencias(),
                            _buildInputArea(),
                          ],
                        ),

                        // Pestaña 1: Chat en tiempo real con el emprendimiento
                        ClientStoreChatPanel(
                          key: ValueKey(_contextoChat?.chatId ?? 'sin-chat'),
                          contexto: _contextoChat,
                          cargandoContexto: _cargandoContextoChat,
                          estaVisible: _tabActual == 1,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDragHandle() {
    return Center(
      child: Container(
        margin: const EdgeInsets.only(top: 10, bottom: 6),
        width: 44,
        height: 4.5,
        decoration: BoxDecoration(
          color: AppTheme.borderOf(context),
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final esChat = _tabActual == 1;
    final nombreTienda = _contextoChat?.nombreEmprendimiento.isNotEmpty == true
        ? _contextoChat!.nombreEmprendimiento
        : _contexto.nombreTienda;
    final chatId = _contextoChat?.chatId ?? '';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              // Avatar con degradado e indicador activo
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [violeta, rosa],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: violeta.withValues(alpha: 0.25),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Icon(
                      esChat
                          ? Icons.chat_bubble_rounded
                          : Icons.auto_awesome_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  Positioned(
                    bottom: -1,
                    right: -1,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: const Color(0xFF15966B),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              // Título y subtítulo dinámico según la pestaña
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      esChat
                          ? nombreTienda
                          : 'Asistente Vendix (Gemini AI)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary(context),
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      esChat
                          ? 'Chat directo con tu emprendimiento'
                          : 'En línea • Conectado a Firebase',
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
              // Botón cerrar
              Container(
                decoration: BoxDecoration(
                  color: AppTheme.surfaceAlt(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: IconButton(
                  icon: Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: AppTheme.textMuted(context),
                  ),
                  constraints:
                      const BoxConstraints(minWidth: 36, minHeight: 36),
                  padding: EdgeInsets.zero,
                  onPressed: () => Navigator.pop(context),
                  tooltip: 'Cerrar panel',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Selector segmentado: [Asistente Vendix | Chat]
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppTheme.surfaceAlt(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderOf(context)),
            ),
            child: StreamBuilder<int>(
              stream: chatId.isNotEmpty
                  ? ChatService.streamNoLeidosCliente(chatId)
                  : Stream.value(0),
              builder: (context, unreadSnap) {
                final noLeidos = unreadSnap.data ?? 0;
                return Row(
                  children: [
                    Expanded(
                      child: _buildSegmentTab(
                        activo: _tabActual == 0,
                        icono: Icons.auto_awesome_rounded,
                        etiqueta: 'Asistente Vendix',
                        onTap: () => setState(() => _tabActual = 0),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: _buildSegmentTab(
                        activo: _tabActual == 1,
                        icono: Icons.chat_bubble_outline_rounded,
                        etiqueta: 'Chat',
                        badge: _tabActual == 1 ? 0 : noLeidos,
                        onTap: () {
                          FocusScope.of(context).unfocus();
                          setState(() => _tabActual = 1);
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentTab({
    required bool activo,
    required IconData icono,
    required String etiqueta,
    required VoidCallback onTap,
    int badge = 0,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
          decoration: BoxDecoration(
            gradient: activo
                ? const LinearGradient(
                    colors: [violeta, violetaGradiente],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: activo ? null : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            boxShadow: activo
                ? [
                    BoxShadow(
                      color: violeta.withValues(alpha: 0.25),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icono,
                size: 16,
                color: activo ? Colors.white : AppTheme.textMuted(context),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  etiqueta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: activo ? FontWeight.w700 : FontWeight.w600,
                    color: activo ? Colors.white : AppTheme.textMuted(context),
                  ),
                ),
              ),
              if (badge > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE03E7D),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badge > 99 ? '99+' : '$badge',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBurbujaPensando() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            width: 28,
            height: 28,
            margin: const EdgeInsets.only(right: 8, bottom: 4),
            decoration: BoxDecoration(
              color: AppTheme.accentSoft(context),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.smart_toy_outlined,
              size: 16,
              color: AppTheme.accent(context),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppTheme.surface(context),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.borderOf(context), width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.accent(context),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Consultando información...',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textMuted(context),
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBurbuja(ChatMessageMock mensaje) {
    final esUsuario = mensaje.isUser;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        mainAxisAlignment: esUsuario ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!esUsuario) ...[
            Container(
              width: 28,
              height: 28,
              margin: const EdgeInsets.only(right: 8, bottom: 4),
              decoration: BoxDecoration(
                color: AppTheme.accentSoft(context),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.smart_toy_outlined,
                size: 16,
                color: AppTheme.accent(context),
              ),
            ),
          ],
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.74,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                gradient: esUsuario
                    ? const LinearGradient(
                        colors: [violeta, violetaGradiente],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                color: esUsuario ? null : AppTheme.surface(context),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(20),
                  topRight: const Radius.circular(20),
                  bottomLeft: Radius.circular(esUsuario ? 20 : 4),
                  bottomRight: Radius.circular(esUsuario ? 4 : 20),
                ),
                border: esUsuario
                    ? null
                    : Border.all(color: AppTheme.borderOf(context), width: 1),
                boxShadow: [
                  BoxShadow(
                    color: esUsuario
                        ? violeta.withValues(alpha: 0.25)
                        : AppTheme.shadowColor(context),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment:
                    esUsuario ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: [
                  Text(
                    mensaje.text,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      color: esUsuario ? Colors.white : AppTheme.textPrimary(context),
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    mensaje.time,
                    style: TextStyle(
                      fontSize: 10,
                      color: esUsuario
                          ? Colors.white.withValues(alpha: 0.7)
                          : AppTheme.textMuted(context),
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSugerencias() {
    return Container(
      color: AppTheme.bg(context),
      padding: const EdgeInsets.only(left: 14, right: 14, bottom: 10),
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _sugerencias.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final sugerencia = _sugerencias[index];
          return ActionChip(
            label: Text(
              sugerencia,
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.accent(context),
                fontWeight: FontWeight.w500,
              ),
            ),
            backgroundColor: AppTheme.surface(context),
            elevation: 0,
            pressElevation: 1,
            side: BorderSide(color: AppTheme.borderOf(context), width: 1),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
            onPressed: () => _enviarMensaje(sugerencia),
          );
        },
      ),
    );
  }

  Widget _buildInputArea() {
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
                enabled: !_escribiendoBot,
                onSubmitted: (_) => _enviarMensaje(),
                decoration: InputDecoration(
                  hintText: _escribiendoBot
                      ? 'Esperando respuesta...'
                      : 'Escribe tu pregunta o duda...',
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
              gradient: (_puedeEnviar && !_escribiendoBot)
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
              boxShadow: (_puedeEnviar && !_escribiendoBot)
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
                icon: const Icon(Icons.send_rounded, size: 20),
                color: Colors.white,
                onPressed: (_puedeEnviar && !_escribiendoBot)
                    ? () => _enviarMensaje()
                    : null,
                tooltip: 'Enviar mensaje',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
