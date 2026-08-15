import 'package:flutter/material.dart';

class ErrorStateWidget extends StatelessWidget {
	final String message;
	final VoidCallback? onRetry;

	const ErrorStateWidget({
		super.key,
		required this.message,
		this.onRetry,
	});

	@override
	Widget build(BuildContext context) {
		return Center(
			child: Padding(
				padding: const EdgeInsets.all(24),
				child: Column(
					mainAxisSize: MainAxisSize.min,
					children: [
						const Icon(Icons.error_outline, size: 44, color: Colors.redAccent),
						const SizedBox(height: 12),
						Text(
							message,
							textAlign: TextAlign.center,
							style: Theme.of(context).textTheme.bodyMedium,
						),
						if (onRetry != null) ...[
							const SizedBox(height: 16),
							ElevatedButton(
								onPressed: onRetry,
								child: const Text('Retry'),
							),
						],
					],
				),
			),
		);
	}
}

