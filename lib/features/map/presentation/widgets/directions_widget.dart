// import 'package:flutter/material.dart';
// import '../../domain/usecases/get_directions_usecase.dart' hide Route;

// /// Виджет отображения маршрута
// /// TODO: Реализовать полноценно когда будет Yandex Routes API
// class DirectionsWidget extends StatelessWidget {
//   final Route? route;
//   final bool isLoading;
//   final VoidCallback? onClose;

//   const DirectionsWidget({
//     super.key,
//     this.route= null,
//     this.isLoading = false,
//     this.onClose,
//   });

//   @override
//   Widget build(BuildContext context) {
//     if (isLoading) {
//       return Container(
//         padding: const EdgeInsets.all(16),
//         decoration: BoxDecoration(
//           color: Colors.white,
//           borderRadius: BorderRadius.circular(12),
//           boxShadow: [
//             BoxShadow(
//               color: Colors.black.withOpacity(0.1),
//               blurRadius: 8,
//               offset: const Offset(0, 2),
//             ),
//           ],
//         ),
//         child: const Row(
//           mainAxisSize: MainAxisSize.min,
//           children: [
//             SizedBox(
//               width: 20,
//               height: 20,
//               child: CircularProgressIndicator(strokeWidth: 2),
//             ),
//             SizedBox(width: 12),
//             Text('Построение маршрута...'),
//           ],
//         ),
//       );
//     }

//     if (route == null) {
//       return const SizedBox.shrink();
//     }

//     return Container(
//       padding: const EdgeInsets.all(16),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(12),
//         boxShadow: [
//           BoxShadow(
//             color: Colors.black.withOpacity(0.1),
//             blurRadius: 8,
//             offset: const Offset(0, 2),
//           ),
//         ],
//       ),
//       child: Row(
//         children: [
//           // Иконка
//           Container(
//             width: 40,
//             height: 40,
//             decoration: BoxDecoration(
//               color: const Color(0xFF3473B1).withOpacity(0.1),
//               borderRadius: BorderRadius.circular(10),
//             ),
//             child: const Icon(Icons.directions, color: const Color(0xFF3473B1), size: 20),
//           ),

//           const SizedBox(width: 12),

//           // Информация о маршруте
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               mainAxisSize: MainAxisSize.min,
//               children: [
//                 Text(
//                   route!.formattedDistance,
//                   style: const TextStyle(
//                     fontSize: 16,
//                     fontWeight: FontWeight.bold,
//                   ),
//                 ),
//                 Text(
//                   route!.formattedDuration,
//                   style: TextStyle(fontSize: 13, color: Colors.grey[600]),
//                 ),
//               ],
//             ),
//           ),

//           // Кнопка закрытия
//           if (onClose != null)
//             IconButton(
//               onPressed: onClose,
//               icon: const Icon(Icons.close),
//               splashRadius: 20,
//             ),
//         ],
//       ),
//     );
//   }
// }

