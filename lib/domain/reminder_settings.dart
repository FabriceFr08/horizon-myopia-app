/// Réglages des rappels. Tout est désactivé tant que l'utilisateur
/// ne l'a pas choisi.
class ReminderSettings {
  const ReminderSettings({
    this.pauses = false,
    this.pauseInterval = 20,
    this.activeStart = 8,
    this.activeEnd = 22,
    this.outdoor = false,
    this.outdoorHour = 16,
    this.night = false,
    this.nightHour = 22,
  });

  /// Rappel de pause 20-20-20, toutes les [pauseInterval] minutes,
  /// entre [activeStart] h et [activeEnd] h, seulement écran allumé.
  final bool pauses;
  final int pauseInterval;
  final int activeStart;
  final int activeEnd;

  /// Rappel à [outdoorHour] h si l'objectif de lumière du jour n'est pas atteint.
  final bool outdoor;
  final int outdoorHour;

  /// Rappel du soir à [nightHour] h.
  final bool night;
  final int nightHour;

  bool get anyEnabled => pauses || outdoor || night;

  ReminderSettings copyWith({
    bool? pauses,
    int? pauseInterval,
    int? activeStart,
    int? activeEnd,
    bool? outdoor,
    int? outdoorHour,
    bool? night,
    int? nightHour,
  }) =>
      ReminderSettings(
        pauses: pauses ?? this.pauses,
        pauseInterval: pauseInterval ?? this.pauseInterval,
        activeStart: activeStart ?? this.activeStart,
        activeEnd: activeEnd ?? this.activeEnd,
        outdoor: outdoor ?? this.outdoor,
        outdoorHour: outdoorHour ?? this.outdoorHour,
        night: night ?? this.night,
        nightHour: nightHour ?? this.nightHour,
      );

  Map<String, Object?> toMap() => {
        'pauses': pauses,
        'pauseInterval': pauseInterval,
        'activeStart': activeStart,
        'activeEnd': activeEnd,
        'outdoor': outdoor,
        'outdoorHour': outdoorHour,
        'night': night,
        'nightHour': nightHour,
      };

  factory ReminderSettings.fromMap(Map<String, Object?> m) {
    const d = ReminderSettings();
    bool b(String k, bool def) => m[k] is bool ? m[k]! as bool : def;
    int i(String k, int def) => m[k] is num ? (m[k]! as num).toInt() : def;
    return ReminderSettings(
      pauses: b('pauses', d.pauses),
      pauseInterval: i('pauseInterval', d.pauseInterval),
      activeStart: i('activeStart', d.activeStart),
      activeEnd: i('activeEnd', d.activeEnd),
      outdoor: b('outdoor', d.outdoor),
      outdoorHour: i('outdoorHour', d.outdoorHour),
      night: b('night', d.night),
      nightHour: i('nightHour', d.nightHour),
    );
  }
}
