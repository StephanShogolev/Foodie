import 'package:flutter/widgets.dart';
import 'package:foodie_core/foodie_core.dart';

import 'theme.dart';

/// The market palette. Each tone is a background with a deeper partner for
/// stripes and markers. [ink] stays readable on both.
enum Tone {
  lime(Color(0xffd8da8e), Color(0xffc3c76a)),
  butter(Color(0xfff6d873), Color(0xffe9bf45)),
  apricot(Color(0xfff6b871), Color(0xffe99b4c)),
  coral(Color(0xfff4a287), Color(0xffe57f5f)),
  blush(Color(0xfff4c4c5), Color(0xffe59fa3)),
  lilac(Color(0xffd1c1ec), Color(0xffb39cdb)),
  sky(Color(0xffaed3ea), Color(0xff7fb4d6)),
  mint(Color(0xffabdcc0), Color(0xff7cc29c)),
  forest(Color(0xff203e1b), Color(0xff35592e), Color(0xfffbfaf8));

  const Tone(this.field, this.deep, [this.ink = brand]);
  final Color field, deep, ink;

  bool get dark => this == forest;

  static const _venues = [coral, sky, butter, mint, lilac, apricot, blush];

  /// The same restaurant or cuisine always gets the same color.
  static Tone of(String seed) {
    final hash = seed.codeUnits.fold(
      7,
      (hash, unit) => (hash * 31 + unit) & 0xffffff,
    );
    return _venues[hash % _venues.length];
  }

  /// Orders change color as they move, in both apps.
  static Tone ofStatus(Status? status) => switch (status) {
    null || Status.accepted => lime,
    Status.placed => butter,
    Status.preparing => apricot,
    Status.ready || Status.delivered => mint,
    Status.waiting => lilac,
    Status.out => sky,
    Status.rejected || Status.canceled => blush,
  };
}
