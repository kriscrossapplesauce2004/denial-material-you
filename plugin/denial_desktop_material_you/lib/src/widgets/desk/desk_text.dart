import 'package:flutter/widgets.dart';

import '../google/google_look.dart';

/// The type of the phone's desk surfaces.
TextStyle deskText(
  BuildContext context,
  Color color,
  double size, {
  FontWeight weight = FontWeight.w400,
}) => TextStyle(
  fontFamily: GoogleLook.fontOf(context),
  fontVariations: [
    ...GoogleLook.rounded,
    FontVariation('wght', weight.value.toDouble()),
  ],
  fontWeight: weight,
  fontSize: size,
  height: 1.25,
  color: color,
  decoration: TextDecoration.none,
);
