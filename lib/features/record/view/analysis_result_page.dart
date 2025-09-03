import 'package:flutter/material.dart';

class AnalysisResultPage extends StatelessWidget {
  final Map<String, dynamic> prediction;
  final Map<String, dynamic> probabilities;

  const AnalysisResultPage({
    Key? key,
    required this.prediction,
    required this.probabilities,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final sortedProbs =
        probabilities.entries.toList()
          ..sort((a, b) => (b.value as double).compareTo(a.value as double));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hasil Analisis'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SafeArea(
        minimum: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Column(
                children: [
                  Icon(Icons.analytics_rounded, color: Colors.teal, size: 50),
                  const SizedBox(height: 12),
                  Text(
                    'Spesies Terdeteksi',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Colors.teal.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      prediction['image_url'],
                      height: 200,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    prediction['common_name_id'],
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.teal,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Probabilitas Prediksi: ${(sortedProbs.first.value * 100).toStringAsFixed(1)}%',
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: Colors.grey[700]),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Detail
              Column(
                children: [
                  _buildDetailRow("Nama ilmiah", prediction['scientific_name']),
                  const Divider(),
                  _buildDetailRow("Genus", prediction['genus']),
                  const Divider(),
                  _buildDetailRow("Subfamili", prediction['subfamily']),
                  const Divider(),
                  _buildDetailRow("Famili", prediction['family']),
                  const Divider(),
                  _buildDetailRow("Ordo", prediction['order']),
                  const Divider(),
                ],
              ),
              const SizedBox(height: 16),

              // Description
              Text(
                prediction['description'],
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  height: 1.5,
                  color: Colors.black87,
                ),
                textAlign: TextAlign.justify,
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(flex: 3, child: Text(value, textAlign: TextAlign.right)),
        ],
      ),
    );
  }
}
