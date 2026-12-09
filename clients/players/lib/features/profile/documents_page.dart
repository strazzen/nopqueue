import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/documents_api.dart';
import '../../l10n/app_localizations.dart';
import '../../state.dart';
import '../../widgets/common.dart';

String documentTypeLabel(AppLocalizations l10n, DocumentType type) => switch (type) {
      DocumentType.medicalCertificate => l10n.docMedical,
      DocumentType.competitiveMedicalCertificate => l10n.docCompetitiveMedical,
      DocumentType.identityDocument => l10n.docIdentity,
      DocumentType.other => l10n.docOther,
    };

/// My documents (medical certificates, identity documents, others) and what my clubs ask for.
class DocumentsPage extends ConsumerWidget {
  const DocumentsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final documents = ref.watch(myDocumentsProvider);
    final clubs = ref.watch(myClubDocumentsProvider).value ?? const <MyClubDocuments>[];

    Future<void> refresh() async {
      refreshDocuments(ref);
      await ref.read(myDocumentsProvider.future);
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.myDocuments)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showUploadDocumentSheet(context, ref),
        icon: const Icon(Icons.upload_file),
        label: Text(l10n.uploadDocument),
      ),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: documents.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(error: e, onRetry: () => refreshDocuments(ref)),
          data: (docs) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              if (clubs.isNotEmpty) ...[
                _Title(l10n.clubRequirements),
                for (final club in clubs) _ClubRequirementsCard(club: club),
                const SizedBox(height: 16),
              ],
              _Title(l10n.yourDocuments),
              if (docs.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(l10n.noDocuments, textAlign: TextAlign.center),
                )
              else
                for (final doc in docs) _DocumentCard(document: doc),
              const SizedBox(height: 12),
              Text(l10n.documentsPrivacyNote, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
      );
}

/// Where I stand with each document a club asks for; a missing one opens the upload with its type.
class _ClubRequirementsCard extends ConsumerWidget {
  const _ClubRequirementsCard({required this.club});

  final MyClubDocuments club;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            title: Text(club.clubName, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: club.isBlocked
                ? Text(l10n.clubBlockedByDocuments, style: TextStyle(color: scheme.error))
                : Text(l10n.clubDocumentsOk),
            leading: Icon(club.isBlocked ? Icons.error_outline : Icons.verified_outlined,
                color: club.isBlocked ? scheme.error : scheme.primary),
          ),
          for (final r in club.requirements)
            ListTile(
              dense: true,
              contentPadding: const EdgeInsets.fromLTRB(72, 0, 16, 0),
              title: Text(documentTypeLabel(l10n, r.type)),
              subtitle: Text([
                r.level == RequirementLevel.required ? l10n.docLevelRequired : l10n.docLevelOptional,
                if (r.reason != null && r.reason!.isNotEmpty) l10n.rejectedBecause(r.reason!),
              ].join(' · ')),
              trailing: _StateChip(state: r.state, optional: r.level != RequirementLevel.required),
              onTap: r.blocks ? () => showUploadDocumentSheet(context, ref, type: r.type) : null,
            ),
        ],
      ),
    );
  }
}

class _StateChip extends StatelessWidget {
  const _StateChip({required this.state, this.optional = false});

  final ComplianceState state;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final (label, color) = switch (state) {
      ComplianceState.approved => (l10n.stateApproved, Colors.green.shade700),
      ComplianceState.pending => (l10n.statePending, scheme.primary),
      ComplianceState.missing => (l10n.stateMissing, optional ? scheme.outline : scheme.error),
      ComplianceState.expired => (l10n.stateExpired, scheme.error),
      ComplianceState.rejected => (l10n.stateRejected, scheme.error),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(99)),
      child: Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

class _DocumentCard extends ConsumerWidget {
  const _DocumentCard({required this.document});

  final MyDocument document;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final expired = document.isExpiredOn(DateTime.now());
    final title = document.type == DocumentType.other && document.description != null
        ? document.description!
        : documentTypeLabel(l10n, document.type);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _actions(context, ref),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(document.isImage ? Icons.image_outlined : Icons.picture_as_pdf_outlined, color: scheme.primary),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(
                      document.expiresOn == null
                          ? l10n.noExpiry
                          : expired
                              ? l10n.expiredOn(formatDate(context, document.expiresOn!))
                              : l10n.expiresOn(formatDate(context, document.expiresOn!)),
                      style: TextStyle(color: expired ? scheme.error : scheme.onSurfaceVariant),
                    ),
                    if (document.reviews.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final r in document.reviews)
                          _ReviewChip(review: r),
                      ]),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.more_vert),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _actions(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final choice = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.visibility_outlined), title: Text(l10n.viewDocument), onTap: () => Navigator.pop(context, 'view')),
          ListTile(leading: const Icon(Icons.upload_file), title: Text(l10n.replaceDocument), onTap: () => Navigator.pop(context, 'replace')),
          ListTile(leading: const Icon(Icons.event_outlined), title: Text(l10n.changeExpiry), onTap: () => Navigator.pop(context, 'expiry')),
          ListTile(leading: const Icon(Icons.delete_outline), title: Text(l10n.deleteDocument), onTap: () => Navigator.pop(context, 'delete')),
        ]),
      ),
    );
    if (choice == null || !context.mounted) return;
    final api = ref.read(documentsApiProvider);
    try {
      switch (choice) {
        case 'view':
          final bytes = await api.download(document.id);
          final folder = await getTemporaryDirectory();
          final file = File('${folder.path}/${document.fileName}');
          await file.writeAsBytes(bytes, flush: true);
          await OpenFilex.open(file.path, type: document.contentType);
        case 'replace':
          await showUploadDocumentSheet(context, ref, type: document.type, description: document.description);
        case 'expiry':
          final picked = await pickExpiry(context, initial: document.expiresOn);
          if (picked == null) return;
          await api.update(document.id, expiresOn: picked, description: document.description);
          refreshDocuments(ref);
          if (context.mounted) showMessage(context, l10n.documentSaved);
        case 'delete':
          final ok = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(l10n.deleteDocument),
              content: Text(l10n.deleteDocumentConfirm),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
                TextButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.delete)),
              ],
            ),
          );
          if (ok != true) return;
          await api.delete(document.id);
          refreshDocuments(ref);
      }
    } catch (e) {
      if (context.mounted) showMessage(context, errorMessage(context, e), error: true);
    }
  }
}

class _ReviewChip extends StatelessWidget {
  const _ReviewChip({required this.review});

  final DocumentClubReview review;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = switch (review.status) {
      ReviewStatus.approved => ComplianceState.approved,
      ReviewStatus.rejected => ComplianceState.rejected,
      ReviewStatus.pending => ComplianceState.pending,
    };
    return Tooltip(
      message: review.reason ?? '',
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text('${review.clubName} ', style: Theme.of(context).textTheme.bodySmall),
        _StateChip(state: state),
        if (review.status == ReviewStatus.rejected && review.reason != null)
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(l10n.rejectedBecause(review.reason!), style: Theme.of(context).textTheme.bodySmall),
          ),
      ]),
    );
  }
}

Future<DateTime?> pickExpiry(BuildContext context, {DateTime? initial}) {
  final today = DateTime.now();
  final first = DateTime(today.year, today.month, today.day);
  return showDatePicker(
    context: context,
    initialDate: initial != null && !initial.isBefore(first) ? initial : first.add(const Duration(days: 365)),
    firstDate: first,
    lastDate: DateTime(today.year + 15),
  );
}

/// Upload (or replace) a document: type, expiry date, file from the camera, the gallery or a PDF,
/// and for medical certificates the consent to the processing of health data.
Future<void> showUploadDocumentSheet(BuildContext context, WidgetRef ref, {DocumentType? type, String? description}) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _UploadSheet(type: type, description: description),
  );
  if (saved == true) {
    refreshDocuments(ref);
    if (context.mounted) showMessage(context, AppLocalizations.of(context).documentSaved);
  }
}

class _UploadSheet extends ConsumerStatefulWidget {
  const _UploadSheet({this.type, this.description});

  final DocumentType? type;
  final String? description;

  @override
  ConsumerState<_UploadSheet> createState() => _UploadSheetState();
}

class _UploadSheetState extends ConsumerState<_UploadSheet> {
  static const _maxBytes = 10 * 1024 * 1024;

  late DocumentType _type = widget.type ?? DocumentType.medicalCertificate;
  late final _description = TextEditingController(text: widget.description ?? '');
  DateTime? _expiresOn;
  List<int>? _bytes;
  String? _fileName;
  bool _consent = false;
  bool _busy = false;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  bool get _needsExpiry => _type != DocumentType.other;

  bool get _valid =>
      _bytes != null &&
      (!_needsExpiry || _expiresOn != null) &&
      (_type != DocumentType.other || _description.text.trim().isNotEmpty) &&
      (!isMedical(_type) || _consent);

  Future<void> _pick(String source) async {
    final l10n = AppLocalizations.of(context);
    final List<int> bytes;
    final String name;
    if (source == 'pdf') {
      final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['pdf']);
      if (files.isEmpty) return;
      bytes = await files.single.readAsBytes();
      name = files.single.name;
    } else {
      final picked = await ImagePicker().pickImage(
        source: source == 'camera' ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 2200,
        maxHeight: 2200,
        imageQuality: 85,
      );
      if (picked == null) return;
      bytes = await picked.readAsBytes();
      name = picked.name.toLowerCase().endsWith('.png') ? picked.name : '${picked.name.split('.').first}.jpg';
    }
    if (!mounted) return;
    if (bytes.length > _maxBytes) {
      showMessage(context, l10n.fileTooLarge, error: true);
      return;
    }
    setState(() {
      _bytes = bytes;
      _fileName = name;
    });
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await ref.read(documentsApiProvider).upload(
            type: _type,
            bytes: _bytes!,
            fileName: _fileName!,
            expiresOn: _expiresOn,
            description: _type == DocumentType.other ? _description.text : null,
            healthDataConsent: isMedical(_type) && _consent,
          );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showMessage(context, errorMessage(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.uploadDocument, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            DropdownButtonFormField<DocumentType>(
              initialValue: _type,
              decoration: InputDecoration(labelText: l10n.documentType),
              items: [
                for (final t in DocumentType.values) DropdownMenuItem(value: t, child: Text(documentTypeLabel(l10n, t))),
              ],
              onChanged: _busy ? null : (t) => setState(() => _type = t ?? _type),
            ),
            if (_type == DocumentType.other) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _description,
                maxLength: 100,
                decoration: InputDecoration(labelText: l10n.documentDescription),
                onChanged: (_) => setState(() {}),
              ),
            ],
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.event_outlined),
              label: Text(_expiresOn == null
                  ? (_needsExpiry ? l10n.chooseExpiry : l10n.chooseExpiryOptional)
                  : l10n.expiresOn(formatDate(context, _expiresOn!))),
              onPressed: _busy
                  ? null
                  : () async {
                      final picked = await pickExpiry(context, initial: _expiresOn);
                      if (picked != null) setState(() => _expiresOn = picked);
                    },
            ),
            const SizedBox(height: 16),
            Text(l10n.documentFile, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(onPressed: _busy ? null : () => _pick('camera'), icon: const Icon(Icons.photo_camera_outlined), label: Text(l10n.photoFromCamera)),
              OutlinedButton.icon(onPressed: _busy ? null : () => _pick('gallery'), icon: const Icon(Icons.photo_library_outlined), label: Text(l10n.photoFromGallery)),
              OutlinedButton.icon(onPressed: _busy ? null : () => _pick('pdf'), icon: const Icon(Icons.picture_as_pdf_outlined), label: Text(l10n.pickPdf)),
            ]),
            if (_fileName != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: [
                  const Icon(Icons.check_circle, size: 18, color: Colors.green),
                  const SizedBox(width: 6),
                  Expanded(child: Text(_fileName!, overflow: TextOverflow.ellipsis)),
                ]),
              ),
            if (isMedical(_type)) ...[
              const SizedBox(height: 12),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _consent,
                onChanged: _busy ? null : (v) => setState(() => _consent = v ?? false),
                title: Text(l10n.healthDataConsent, style: Theme.of(context).textTheme.bodySmall),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _valid && !_busy ? _save : null,
              child: _busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(l10n.save),
            ),
          ],
        ),
      ),
    );
  }
}
