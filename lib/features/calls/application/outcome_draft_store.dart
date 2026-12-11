import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:myconnect_api/myconnect_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persisted draft payload for an unsaved call outcome form.
class OutcomeDraft {
  /// Creates an [OutcomeDraft].
  const OutcomeDraft({
    this.disposition,
    this.notes = '',
    this.callbackAt,
  });

  /// Restores an [OutcomeDraft] from decoded JSON.
  factory OutcomeDraft.fromJson(Map<String, dynamic> json) {
    final rawDisp = json['disposition']?.toString();
    Disposition? parsedDisp;
    if (rawDisp != null && rawDisp.isNotEmpty) {
      for (final d in Disposition.values) {
        if (d.value == rawDisp) {
          parsedDisp = d;
          break;
        }
      }
    }
    final rawCallback = json['callback_at']?.toString();
    return OutcomeDraft(
      disposition: parsedDisp,
      notes: json['notes']?.toString() ?? '',
      callbackAt:
          rawCallback != null ? DateTime.tryParse(rawCallback)?.toUtc() : null,
    );
  }

  /// Selected business disposition.
  final Disposition? disposition;

  /// Draft notes text.
  final String notes;

  /// Scheduled callback timestamp (UTC) when `callback_requested`.
  final DateTime? callbackAt;

  /// Encodes this draft to JSON.
  Map<String, dynamic> toJson() => {
        if (disposition != null) 'disposition': disposition!.value,
        'notes': notes,
        if (callbackAt != null)
          'callback_at': callbackAt!.toUtc().toIso8601String(),
      };
}

/// Persistence abstraction for outcome drafts keyed by `callId`.
abstract interface class OutcomeDraftStore {
  /// Reads the saved draft for [callId], or `null` if none exists.
  Future<OutcomeDraft?> readDraft(String callId);

  /// Saves [draft] for [callId].
  Future<void> saveDraft(String callId, OutcomeDraft draft);

  /// Deletes the saved draft for [callId].
  Future<void> deleteDraft(String callId);
}

/// [OutcomeDraftStore] backed by `shared_preferences`.
class SharedPreferencesOutcomeDraftStore implements OutcomeDraftStore {
  /// Creates a [SharedPreferencesOutcomeDraftStore].
  const SharedPreferencesOutcomeDraftStore();

  static String _key(String callId) => 'outcome_draft_$callId';

  Future<SharedPreferences?> _prefsOrNull() async {
    try {
      return await SharedPreferences.getInstance();
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<OutcomeDraft?> readDraft(String callId) async {
    final prefs = await _prefsOrNull();
    final raw = prefs?.getString(_key(callId));
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return OutcomeDraft.fromJson(decoded);
      }
      if (decoded is Map) {
        return OutcomeDraft.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  @override
  Future<void> saveDraft(String callId, OutcomeDraft draft) async {
    final prefs = await _prefsOrNull();
    await prefs?.setString(_key(callId), jsonEncode(draft.toJson()));
  }

  @override
  Future<void> deleteDraft(String callId) async {
    final prefs = await _prefsOrNull();
    await prefs?.remove(_key(callId));
  }
}
