import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snakecare_mobile/src/core/network/api_client.dart';

class HospitalDoctorsScreen extends ConsumerStatefulWidget {
  const HospitalDoctorsScreen({required this.accessToken, super.key});
  final String accessToken;
  @override
  ConsumerState<HospitalDoctorsScreen> createState() =>
      _HospitalDoctorsScreenState();
}

class _HospitalDoctorsScreenState extends ConsumerState<HospitalDoctorsScreen> {
  final _email = TextEditingController();
  final _reference = TextEditingController();
  Map<String, dynamic>? _data;
  String? _hospital;
  String? _error;
  bool _busy = false;
  Options get _auth =>
      Options(headers: {'Authorization': 'Bearer ${widget.accessToken}'});

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _email.dispose();
    _reference.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final response = await ref.read(dioProvider).get<Map<String, dynamic>>(
            '/api/v1/hospital-doctors',
            options: _auth,
          );
      if (mounted) {
        setState(() {
          _data = response.data;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'Could not load hospital staff. Check your access and retry.',);
      }
    }
  }

  Future<void> _enroll() async {
    if (_hospital == null ||
        !_email.text.contains('@') ||
        _reference.text.trim().length < 3) {
      setState(() => _error =
          'Select a hospital and enter the doctor email and verification reference.',);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(dioProvider).post<Map<String, dynamic>>(
        '/api/v1/hospital-doctors',
        options: _auth,
        data: {
          'hospital_id': _hospital,
          'email': _email.text.trim(),
          'verification_reference': _reference.text.trim(),
        },
      );
      _email.clear();
      _reference.clear();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'Doctor enrolled. They can sign in again to open their doctor interface.',),),
        );
      }
    } on DioException catch (error) {
      final body = error.response?.data;
      if (mounted) {
        setState(
          () => _error = body is Map && body['detail'] is String
              ? body['detail'] as String
              : 'Enrollment failed. Please retry.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Doctors & hospital staff'),
          actions: [
            IconButton(
                onPressed: _busy ? null : _load,
                icon: const Icon(Icons.refresh),
                tooltip: 'Refresh',),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text('Enroll verified doctors in your hospital',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600),),
            const SizedBox(height: 8),
            const Text(
                'Check the doctor’s professional credentials before enrollment. The doctor must have a registered account with a verified email.',),
            const SizedBox(height: 20),
            if (_error != null)
              Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),),
            if (_data == null && _error == null)
              const LinearProgressIndicator(),
            if (_data != null) ...[
              DropdownButtonFormField<String>(
                initialValue: _hospital,
                decoration: const InputDecoration(labelText: 'Your hospital'),
                items: [
            for (final h in (_data!['hospitals'] as List).cast<Map<String, dynamic>>())
                    DropdownMenuItem(
                        value: h['id'] as String,
                        child: Text(h['name'] as String),),
                ],
                onChanged:
                    _busy ? null : (value) => setState(() => _hospital = value),
              ),
              TextField(
                  controller: _email,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                      labelText: 'Doctor’s verified email',),),
              TextField(
                  controller: _reference,
                  enabled: !_busy,
                  maxLength: 120,
                  decoration: const InputDecoration(
                      labelText: 'Credential verification reference',),),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _busy ? null : _enroll,
                icon: const Icon(Icons.person_add_alt),
                label: Text(_busy ? 'Saving…' : 'Enroll doctor'),
              ),
              const SizedBox(height: 28),
              const Text('Hospital doctor roster',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),),
              if ((_data!['doctors'] as List).isEmpty)
                const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('No doctors enrolled yet.'),),
        for (final doctor in (_data!['doctors'] as List).cast<Map<String, dynamic>>())
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.medical_services_outlined),
                    title: Text((doctor['name'] ?? doctor['email']) as String),
                    subtitle: Text(
                        '${doctor['email']} • ${doctor['verification_reference']}',),
                    trailing: const Chip(label: Text('Enrolled')),
                  ),
                ),
            ],
          ],
        ),
      );
}
