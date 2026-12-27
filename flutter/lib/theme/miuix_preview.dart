import 'package:flutter/material.dart';
import 'theme.dart';

/// The gallery renders the same theme as production after M1 approval.
ThemeData hayPetMiuixPreviewTheme(Brightness brightness) =>
    brightness == Brightness.dark ? HayPetTheme.dark : HayPetTheme.light;
