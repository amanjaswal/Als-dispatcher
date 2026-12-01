import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import '../Controller/contact_controller.dart';
import '../Controller/message_controller.dart';
import '../Messaging/location.dart';
import '../Messaging/message_type.dart';
import '../Model/chat_record.dart';
import '../Model/loas_stop.dart';
import '../Services/notification_handler.dart';
import '../Services/verifytoken.dart';
import '../theme/theme.dart';
import 'attachment.dart';
import 'chat_bubble.dart';
import 'chat_header.dart';
import 'load_card.dart';
import 'media_bubble.dart';
import 'message_card.dart';
import 'replay1.dart';

enum MessageFilterType { all, trip }

/// Real chat screen (same widgets as ChatPreviewScreen, but fed by MessageController).
/// Open it with: Get.to(() => ChatScreen(guid: c.guid, name: c.name, isOnline: online));
class ChatScreen extends StatefulWidget {
  final String guid; // the other person's GUID
  final String name;
  final String contactType;
  final bool isOnline;

  const ChatScreen({
    super.key,
    required this.guid,
    required this.name,
    required this.contactType,
    this.isOnline = false,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _ctrl = TextEditingController();
  late final MessageController _c;
  late final ContactController _contacts;
  MessageFilterType _filterType = MessageFilterType.all;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();

    _c = Get.isRegistered<MessageController>()
        ? Get.find<MessageController>()
        : Get.put(MessageController(), permanent: true);

    _contacts = Get.isRegistered<ContactController>()
        ? Get.find<ContactController>()
        : Get.put(ContactController(), permanent: true);

    ChatNotificationHandler.openChatGuid = widget.guid;

    _contacts.openChat(widget.guid);

    _c.isOnetoOneChatOpen.value = true;
    _c.openChat(widget.guid).then((_) {
      _c.fetchHistory(widget.guid, widget.contactType);
    });
    _scroll.addListener(() {
      if (!_scroll.hasClients) return;
      final p = _scroll.position;
      if (p.pixels >= p.maxScrollExtent - 200) {
        _c.loadOlder();
      }
    });
  }

  @override
  void dispose() {
    final key = widget.guid.trim().toLowerCase();

    if (_contacts.activeChatGuid == key) {
      _contacts.closeChat();
    }
    if (_c.openGuid.value == widget.guid) {
      _c.closeChat();
    }

    if (ChatNotificationHandler.openChatGuid == widget.guid) {
      ChatNotificationHandler.openChatGuid = null;
    }
    _scroll.dispose();
    _ctrl.dispose();
    _c.selectedTripId.value = 0;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _contacts.syncLastMessages(),
    );
    super.dispose();
  }

  verifyToken() async {
    bool verifyToken = await AuthHelper.logoutUser();
  }

  void _showMessageFilter() {
    // 0 = All Messages, otherwise tripId
    int selectedTripId = _c.selectedTripId.value;

    Get.bottomSheet(
      StatefulBuilder(
        builder: (context, setModalState) {
          return Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Filter Messages',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: ChatUi.ink,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          color: ChatUi.ink,
                        ),
                        onPressed: () => Get.back(),
                      ),
                    ],
                  ),
                  const Divider(height: 1, color: ChatUi.line),
                  const SizedBox(height: 20),
                  const Text(
                    'Select Trip',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: ChatUi.ink,
                    ),
                  ),
                  const SizedBox(height: 8),

                  Obx(() {
                    // unique trips by tripId
                    final seen = <int>{};
                    final trips = _c.recentTrips
                        .where((t) => seen.add(t.tripId))
                        .toList();

                    // selected value must match exactly one item
                    final value =
                        (selectedTripId != 0 &&
                            trips.any((t) => t.tripId == selectedTripId))
                        ? selectedTripId
                        : 0;

                    return DropdownButtonFormField<int>(
                      value: value,
                      isExpanded: true,
                      menuMaxHeight: 350,
                      decoration: InputDecoration(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: ChatUi.line),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: ChatUi.brand),
                        ),
                      ),
                      items: [
                        const DropdownMenuItem<int>(
                          value: 0,
                          child: Text('All Messages'),
                        ),
                        ...trips.map(
                          (t) => DropdownMenuItem<int>(
                            value: t.tripId,
                            child: Text(
                              'Trip #${t.tripNumber}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (v) =>
                          setModalState(() => selectedTripId = v ?? 0),
                    );
                  }),

                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ChatUi.brand,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () {
                        _c.selectedTripId.value = selectedTripId; // 0 = all
                        _filterType = selectedTripId == 0
                            ? MessageFilterType.all
                            : MessageFilterType.trip;
                        Get.back();
                      },
                      child: const Text(
                        'Apply',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      isScrollControlled: true,
    );
  }

  List<ChatRecord> get _visibleMessages {
    final tripId = _c.selectedTripId.value; // read inside Obx, so it's tracked
    if (tripId == 0) return _c.messages;

    return _c.messages.where((r) => _tripIdOf(r) == tripId).toList();
  }

  int? _tripIdOf(ChatRecord r) {
    final id = r.packet.data.tripId;
    return id == null ? null : int.tryParse('$id');
  }

  Widget _selectedTripChip() {
    return Obx(() {
      final id = _c.selectedTripId.value;
      if (id == 0) return const SizedBox.shrink(); // nothing when "All"

      final trip = _c.recentTrips.firstWhereOrNull((t) => t.tripId == id);
      final label = trip != null ? 'Trip #${trip.tripNumber}' : 'Trip ID $id';

      return Container(
        width: double.infinity,
        color: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 5, 4, 5),
            decoration: BoxDecoration(
              color: ChatUi.brand.withOpacity(.10),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: ChatUi.brand.withOpacity(.25)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.local_shipping_rounded,
                  size: 14,
                  color: ChatUi.brand,
                ),
                const SizedBox(width: 6),
                Text(
                  'Trip attached $label',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: ChatUi.brand,
                  ),
                ),
                const SizedBox(width: 4),
                InkWell(
                  onTap: () => _c.selectedTripId.value = 0, // clear filter
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: ChatUi.brand,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Future<void> _openTripDetails({
    String fleetId = "",
    String tripId = "",
  }) async {
    await checkLogout(fleetId: fleetId, tripId: tripId);
  }

  bool _asBool(dynamic v) {
    if (v is bool) return v;

    final s = v?.toString().trim().toLowerCase();
    return s == 'true' || s == '1';
  }

  Future<void> checkLogout({String fleetId = "", String tripId = ""}) async {
    try {
      final Map<String, String> param = {
        ApiParams.deviceId: deviceId!,
        ApiParams.driverId: driverId!,
        ApiParams.companyId: companyId!,
        ApiParams.tripDriverMappingAuditTrialID: fleetId,
        ApiParams.tripId: tripId,
      };

      final value = await CallApi().globleFunctiontocallAPI(
        ApiEndpoints.getTripFleetLoadStatus,
        param,
        context,
      );

      if (!mounted) return;

      // API failed or returned no response.
      if (value == null) {
        await _openNewJobsScreen();
        return;
      }

      final response = json.decode(value.body);

      if (response is! Map) {
        await _openNewJobsScreen();
        return;
      }

      // API returned failure.
      if (response["Status"] != true || response["Data"] == null) {
        if (response["Message"] == "Device Logout") {
          clearData();
          return;
        }

        await _openNewJobsScreen();
        return;
      }

      dynamic data = response["Data"];

      if (data is List) {
        data = data.isNotEmpty ? data.first : null;
      }

      if (data is! Map) {
        await _openNewJobsScreen();
        return;
      }

      final isAccepted = _asBool(data["IsJobAccepted"]);
      final isAssigned = _asBool(data["IsJobAssigned"]);
      final isDelivered = _asBool(data["IsDelivered"]);

      final Widget? screen = isDelivered
          ? TripHistoryPage()
          : isAccepted
          ? InternationTripsScreen()
          : isAssigned
          ? NewJobsScreen()
          : null;

      if (screen == null) {
        await _openNewJobsScreen();
        return;
      }

      _contacts.closeChat();

      await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

      if (!mounted) return;

      _contacts.openChat(widget.guid);
      _contacts.syncLastMessages();
    } catch (e, stackTrace) {
      debugPrint('checkLogout error: $e');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        await _openNewJobsScreen();
      }
    }
  }

  Future<void> _openNewJobsScreen() async {
    if (!mounted) return;

    _contacts.closeChat();

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => NewJobsScreen()),
    );

    if (!mounted) return;

    _contacts.openChat(widget.guid);
    _contacts.syncLastMessages();
  }

  // ------------------------------------------------------------ attachments
  final ImagePicker _picker = ImagePicker();

  /// Files chosen but NOT sent yet. Shown above the input, each with an X.
  final List<PendingMedia> _pending = [];

  /// Adds picked files to the pending list (max files + max size checked).
  Future<void> _addPending(List<File> files, String type) async {
    final add = <PendingMedia>[];
    var tooBig = 0;
    var overLimit = false;

    for (final f in files) {
      if (_pending.length + add.length >= MessageController.maxFilesPerSend) {
        overLimit = true;
        break;
      }
      // images are compressed in sendMedia, which checks the final size again
      if (type != 'image' &&
          await f.length() > MessageController.maxMediaBytes) {
        tooBig++;
        continue;
      }
      add.add(PendingMedia(f, type));
    }

    if (!mounted) return;
    setState(() => _pending.addAll(add));
    if (tooBig > 0)
      _toast(
        '$tooBig file(s) too large (max ${MessageController.maxMediaMb} MB)',
      );
    if (overLimit) {
      _toast('Max ${MessageController.maxFilesPerSend} files at a time');
    }
  }

  Future<void> _pickFromGallery() async {
    _c.showAttach.value = false;
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      final imgs = await _picker.pickMultiImage(imageQuality: 80, limit: 5);
      if (imgs.isEmpty) return;
      await _addPending(imgs.map((x) => File(x.path)).toList(), 'image');
    } catch (e) {
      _toast('Could not open gallery');
    }
  }

  Future<void> _pickFromCamera() async {
    _c.showAttach.value = false;
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      final XFile? img = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
      );
      if (img == null) return;
      await _addPending([File(img.path)], 'image'); // adds to the list
    } catch (e) {
      _toast('Could not open camera');
    }
  }

  Future<void> _pickDocument() async {
    _c.showAttach.value = false;
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowMultiple: true,
        allowedExtensions: ['pdf', 'doc', 'docx', 'xls', 'xlsx', 'txt'],
      );
      if (result == null) return;

      final files = result.files
          .where((f) => f.path != null)
          .map((f) => File(f.path!))
          .toList();
      await _addPending(files, 'document');
    } catch (e) {
      _toast('Could not pick document');
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _send() {
    final text = _ctrl.text.trim();

    // files attached: send them in ONE message, the text becomes the caption
    if (_pending.isNotEmpty) {
      final files = List<PendingMedia>.of(_pending);
      _ctrl.clear();
      setState(_pending.clear);
      _sendAttachments(files, caption: text);
      return;
    }

    // plain text
    if (!signalRModel.isConnected.value) {
      showFlushbar(
        context,
        "Hub is not connected. Please verify your connection.",
      );
      return;
    }
    if (text.isEmpty) return;
    _ctrl.clear();

    final id = _c.selectedTripId.value; // 0 = no trip selected
    final trip = id == 0
        ? null
        : _c.recentTrips.firstWhereOrNull((t) => t.tripId == id);

    _c.sendText(
      widget.guid,
      text,
      tripId: trip?.tripId.toString(),
      tripNumber: trip?.tripNumber,
    );
  }

  /// Upload + send. Limits are checked again inside sendMedia.
  Future<void> _sendAttachments(
    List<PendingMedia> files, {
    String caption = '',
  }) async {
    final id = _c.selectedTripId.value;
    final trip = id == 0
        ? null
        : _c.recentTrips.firstWhereOrNull((t) => t.tripId == id);
    try {
      await _c.sendMedia(
        widget.guid,
        files,
        caption: caption,
        tripId: trip?.tripId.toString(),
        tripNumber: trip?.tripNumber,
      );
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      _toast(msg.isEmpty ? 'Upload failed' : msg);
    }
  }

  /// Strip of the picked files above the input (X removes one file).
  Widget _pendingPreview() {
    if (_pending.isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${_pending.length} file${_pending.length > 1 ? 's' : ''} selected',
            style: const TextStyle(fontSize: 12, color: ChatUi.muted),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 88,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: _pending.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) => _pendingTile(i),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pendingTile(int i) {
    final item = _pending[i];
    final isImage = item.type == 'image';
    final name = item.file.path.split('/').last;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 6, right: 6),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: isImage
                ? Image.file(
                    item.file,
                    width: 80,
                    height: 80,
                    fit: BoxFit.cover,
                    cacheWidth: 240,
                  )
                : Container(
                    width: 120,
                    height: 80,
                    padding: const EdgeInsets.all(8),
                    color: ChatUi.brand.withOpacity(.08),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.insert_drive_file_rounded,
                          color: ChatUi.brand,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: ChatUi.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: GestureDetector(
            onTap: () => setState(() => _pending.removeAt(i)),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                color: ChatUi.ink,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.close_rounded,
                size: 14,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ChatUi.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Obx(() {
              final contact = _contacts.contacts.firstWhereOrNull(
                (e) => e.guid == widget.guid,
              );

              final online = contact != null
                  ? _contacts.isOnline(contact.userId)
                  : widget.isOnline;

              return ChatHeader(
                name: widget.name,
                contactType: widget.contactType,
                initials: _initials(widget.name),
                isOnline: online,
                onBack: () => Navigator.maybePop(context),
                onSearch: () {},
                onFilter: _showMessageFilter,
              );
            }),

            _selectedTripChip(),

            Obx(
              () => signalRModel.isConnected.value
                  ? const SizedBox.shrink()
                  : Container(
                      width: double.infinity,
                      color: const Color(0xffFEF3C7),
                      padding: const EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: 12,
                      ),
                      child: const Text(
                        'Connecting...',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Color(0xff92400E),
                        ),
                      ),
                    ),
            ),

            // thin bar while files are uploading
            Obx(
              () => _c.uploading.value
                  ? const LinearProgressIndicator(minHeight: 2)
                  : const SizedBox.shrink(),
            ),

            Expanded(
              child: Obx(() {
                final list = _visibleMessages;
                final loading = _c.isLoadingOlder.value;

                if (list.isEmpty) {
                  if (_c.hasMoreOlder.value && !loading) {
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => _c.loadOlder(),
                    );
                  }
                  return const Center(child: Text('No messages found'));
                }

                return ListView.builder(
                  controller: _scroll,
                  reverse: true,
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                  itemCount: list.length + 1, // +1 = loader row at the top
                  itemBuilder: (_, i) {
                    if (i == list.length) {
                      return loading
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: Center(
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                            )
                          : const SizedBox.shrink();
                    }
                    return _item(list[i]);
                  },
                );
              }),
            ),

            Obx(
              () => _c.showAttach.value
                  ? AttachmentSheet(
                      onGallery: _pickFromGallery,
                      onCamera: _pickFromCamera,
                      onDoc: _pickDocument,
                      onClose: () => _c.showAttach.value = false,
                    )
                  : const SizedBox.shrink(),
            ),
            _pendingPreview(),
            _keyboardHideButton(), // iOS: button just above the keyboard
            ChatInputBar(
              controller: _ctrl,
              onAttach: () => _c.showAttach.toggle(),
              onSend: _send,
            ),
          ],
        ),
      ),
    );
  }

  /// iOS has no key to close the keyboard. Shows a small "Hide" button
  /// right above the keyboard, only while the keyboard is open.
  Widget _keyboardHideButton() {
    final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;
    if (!Platform.isIOS || !keyboardOpen) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 0),
      alignment: Alignment.centerRight,
      child: TextButton.icon(
        onPressed: () => FocusManager.instance.primaryFocus?.unfocus(),
        icon: const Icon(Icons.keyboard_hide_rounded, size: 20),
        label: const Text(
          'Hide',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        style: TextButton.styleFrom(
          foregroundColor: ChatUi.brand,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
    );
  }

  // ------------------------------------------------------------ one message
  Widget _item(ChatRecord r) {
    final d = r.packet.data;
    final m = r.packet.metaData;
    final time = _time(m.utcTimestamp);
    final tripNo = d.tripNumber ?? m.tripNumber ?? '';
    final senderName = r.senderName.isNotEmpty
        ? r.senderName
        : (m.senderName ?? '');
    final loadNo =
        d.load?.loadNumber ??
        ((m.load?.isNotEmpty ?? false) ? m.load!.first.loadNumber : null) ??
        '';

    // ---- MEDIA FIRST: one bubble with all files of the message ----
    final media = _c.mediaOf(r);
    if (media.isNotEmpty) {
      final tid = int.tryParse(r.packet.metaData.tripId ?? '') ?? 0;

      return _Row(
        isSender: r.isOutgoing,
        child: _withTime(
          MediaBubble(
            messageId: r.messageId,
            items: media,
            loadNo: loadNo,
            tripNo: tripNo,
            caption: (d.Message ?? '').trim(),
            isSender: r.isOutgoing,
            senderName: senderName,
            status: r.isOutgoing ? r.status : null,
            onHeaderTap: () {
              if (tid == 0) return;
              setState(() {
                if (_c.selectedTripId.value == tid) {
                  _c.selectedTripId.value = 0; // tap again = clear
                  _filterType = MessageFilterType.all;
                } else {
                  _c.selectedTripId.value = tid;
                  _filterType = MessageFilterType.trip;
                }
              });
            },
          ),
          time,
          isSender: r.isOutgoing,
          sent: r.status == MessageStatus.sent,
          senderName: senderName,
        ),
      );
    }
    switch (MessageType.fromValue(d.messageType)) {
      case MessageType.tripCreation:
        {
          LoadCardModel card;
          String fleetId = '';
          try {
            final message = d.Message;

            if (message == null || message.trim().isEmpty) {
              throw const FormatException('Empty trip creation message');
            }

            final decoded = jsonDecode(message);

            if (decoded is! Map<String, dynamic>) {
              throw const FormatException('Invalid trip creation JSON');
            }

            fleetId =
                (decoded['FleetId'] ??
                        decoded['fleetId'] ??
                        decoded['FleetID'] ??
                        '')
                    .toString();

            card = LoadCardModel.fromJson(decoded);
          } catch (e) {
            debugPrint('Failed to parse trip creation card: $e');

            card = LoadCardModel(
              tripNumber: tripNo,
              loadNumber: loadNo,
              startLocation: _place(d.startLocation),
              endLocation: _place(d.endLocation),
              truck: d.truckTrailerInfo?.truck ?? '-',
              trailer: (d.truckTrailerInfo?.trailer ?? const []).join(','),
            );
          }

          return _Row(
            isSender: r.isOutgoing,
            child: _withTime(
              LoadCard(
                data: card,
                onViewDetails: () async {
                  await _openTripDetails(
                    fleetId: fleetId,
                    tripId: card.tripId.toString(),
                  );
                },
              ),
              time,
              isSender: r.isOutgoing,
              sent: r.status == MessageStatus.sent,
            ),
          );
        }

      case MessageType.normalMessageWithTripLoad:
        final tid = int.tryParse(r.packet.metaData.tripId ?? '') ?? 0;
        return _Row(
          isSender: r.isOutgoing,
          child: _withTime(
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (tid == 0) return;
                setState(() {
                  if (_c.selectedTripId.value == tid) {
                    _c.selectedTripId.value = 0; // tap again = clear
                    _filterType = MessageFilterType.all;
                  } else {
                    _c.selectedTripId.value = tid;
                    _filterType = MessageFilterType.trip;
                  }
                });
              },
              child: MessageCard(
                loadNo: loadNo,
                tripNo: tripNo,
                message: d.Message ?? '',
                time: '',
                isSender: false,
              ),
            ),
            time,
            isSender: r.isOutgoing,
            sent: r.status == MessageStatus.sent,
          ),
        );

      // media without any file info (should not happen): plain text bubble
      case MessageType.mediaMessage:
      case MessageType.mediaMessageWithTripLoad:
        return _Row(
          isSender: r.isOutgoing,
          child: _withTime(
            ChatBubble(
              text: '📎 ${d.Message ?? d.mediaType ?? 'Attachment'}',
              time: time,
              isSender: r.isOutgoing,
              isDelivered: r.status == MessageStatus.sent,
              senderName: senderName,
              contactType: widget.contactType,
            ),
            time,
            isSender: r.isOutgoing,
            sent: r.status == MessageStatus.sent,
          ),
        );

      case MessageType.normalMessage:
        return _Row(
          isSender: r.isOutgoing,
          child: _withTime(
            ChatBubble(
              text: d.Message ?? '',
              time: time,
              isSender: r.isOutgoing,
              isDelivered: r.status == MessageStatus.sent,
              senderName: senderName,
              contactType: widget.contactType,
            ),
            time,
            isSender: r.isOutgoing,
            sent: r.status == MessageStatus.sent,
          ),
        );
    }
  }

  /// Time under a message. With [isSender] it moves to the right and shows a tick.
  Widget _withTime(
    Widget card,
    String time, {
    bool isSender = false,
    bool sent = false,
    String senderName = '',
  }) => Column(
    crossAxisAlignment: isSender
        ? CrossAxisAlignment.end
        : CrossAxisAlignment.start,
    children: [
      isSender == false && senderName.isNotEmpty
          ? Text(
              senderName,
              style: const TextStyle(fontSize: 11, color: ChatUi.ink),
            )
          : SizedBox(),
      card,
      const SizedBox(height: 3),
      Row(
        mainAxisSize: MainAxisSize.min,
        // mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(time, style: const TextStyle(fontSize: 11, color: ChatUi.muted)),

          if (isSender) ...[
            const SizedBox(width: 4),
            Icon(
              Icons.done_rounded,
              size: 14,
              color: sent ? ChatUi.brand : ChatUi.muted,
            ),
          ],
        ],
      ),
    ],
  );

  // --------------------------------------------------------------- helpers
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  String _time(DateTime utc) {
    final t = utc.toLocal();
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final mm = t.minute.toString().padLeft(2, '0');
    return '${h.toString().padLeft(2, '0')}:$mm ${t.hour >= 12 ? 'PM' : 'AM'}';
  }

  String _dateTime(DateTime? utc) {
    if (utc == null) return '-';
    final t = utc.toLocal();
    return '${t.day.toString().padLeft(2, '0')} ${_months[t.month - 1]}, ${_time(utc)}';
  }

  String _place(Location? l) {
    if (l == null) return '-';
    final stateZip = [
      l.state,
      l.zip,
    ].where((e) => (e ?? '').isNotEmpty).join(' ');
    final s = [l.city, stateZip].where((e) => (e ?? '').isNotEmpty).join(', ');
    return s.isEmpty ? '-' : s;
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty);
    if (parts.isEmpty) return '?';
    return parts.take(2).map((e) => e[0].toUpperCase()).join();
  }
}

class _Row extends StatelessWidget {
  final bool isSender;
  final Widget child;
  const _Row({required this.isSender, required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Align(
        alignment: isSender ? Alignment.centerRight : Alignment.centerLeft,
        child: child,
      ),
    );
  }
}
