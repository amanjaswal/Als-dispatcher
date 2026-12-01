// import 'package:als_dispatch/Chat/Model/load_cardmodel.dart';
// import 'package:als_dispatch/Chat/Screens/attachment.dart';
// import 'package:als_dispatch/Chat/Screens/message_card.dart';
// import 'package:als_dispatch/Chat/Screens/replay1.dart';
// import 'package:als_dispatch/Chat/theme/theme.dart';
// import 'package:flutter/material.dart';

// import 'chat_bubble.dart';
// import 'chat_header.dart';
// import 'load_card.dart';

// // ============================================================
// // DEMO SCREEN (static data, run it to preview the UI)
// // ============================================================
// class ChatPreviewScreen extends StatefulWidget {
//   const ChatPreviewScreen({super.key});

//   @override
//   State<ChatPreviewScreen> createState() => _ChatPreviewScreenState();
// }

// class _ChatPreviewScreenState extends State<ChatPreviewScreen> {
//   final _ctrl = TextEditingController();
//   bool _showAttach = false;

//   @override
//   void dispose() {
//     _ctrl.dispose();
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) {
//     // reverse: true -> index 0 is the newest message
//     return Scaffold(
//       backgroundColor: ChatUi.bg,
//       body: SafeArea(
//         bottom: false,
//         child: Column(
//           children: [
//             ChatHeader(
//               name: 'Dispatch Desk',
//               initials: 'DD',
//               isOnline: true,
//               onBack: () => Navigator.maybePop(context),
//               onSearch: () {},
//             ),
//             Expanded(
//               child: ListView(
//                 reverse: true,
//                 padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
//                 children: [
//                   const _Row(
//                     isSender: true,
//                     child: ChatBubble(
//                       text: 'On my way, will update at pickup.',
//                       time: '09:42 AM',
//                       isSender: true,
//                       isDelivered: true,
//                     ),
//                   ),
//                   const _Row(
//                     isSender: false,
//                     child: ChatBubble(
//                       text: 'Please confirm the pickup time.',
//                       time: '09:40 AM',
//                       isSender: false,
//                     ),
//                   ),
//                   _Row(
//                     isSender: false,
//                     child: Column(
//                       crossAxisAlignment: CrossAxisAlignment.start,
//                       children: const [
//                         LoadCard(
//                           data: LoadCardData(
//                             loadNo: '#LD-48213',
//                             tripNo: 'TR-9087',
//                             startLocation: 'Chicago, IL 60629',
//                             endLocation: 'Dallas, TX 75201',
//                             truck: 'T-212',
//                             trailer: 'TL-58,TL-59,TL-60',
//                             pickupDateTime: '12 Oct, 08:30 AM',
//                             deliveryDateTime: '13 Oct, 04:00 PM',
//                           ),
//                         ),
//                         SizedBox(height: 3),
//                         Text(
//                           '09:38 AM',
//                           style: TextStyle(fontSize: 11, color: ChatUi.muted),
//                         ),
//                       ],
//                     ),
//                   ),

//                   _Row(
//                     isSender: false,
//                     child: Column(
//                       crossAxisAlignment: CrossAxisAlignment.start,
//                       children: const [
//                         MessageCard(
//                           loadNo: '#LD-48213',
//                           tripNo: 'TR-9087',
//                           message: 'Hlo',
//                         ),
//                         SizedBox(height: 3),
//                         Text(
//                           '09:38 AM',
//                           style: TextStyle(fontSize: 11, color: ChatUi.muted),
//                         ),
//                       ],
//                     ),
//                   ),
//                 ],
//               ),
//             ),
//             if (_showAttach)
//               AttachmentSheet(
//                 onGallery: () {},
//                 onCamera: () {},
//                 onDoc: () {},
//                 onClose: () => setState(() => _showAttach = false),
//               ),
//             ChatInputBar(
//               controller: _ctrl,
//               onAttach: () => setState(() => _showAttach = !_showAttach),
//               onSend: () {},
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }

// class _Row extends StatelessWidget {
//   final bool isSender;
//   final Widget child;
//   const _Row({required this.isSender, required this.child});

//   @override
//   Widget build(BuildContext context) {
//     return Padding(
//       padding: const EdgeInsets.symmetric(vertical: 5),
//       child: Align(
//         alignment: isSender ? Alignment.centerRight : Alignment.centerLeft,
//         child: child,
//       ),
//     );
//   }
// }
