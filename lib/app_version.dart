import 'package:flutter/material.dart';

const toyTownVersion = '1.0.90';

void showToyTownVersion(BuildContext context) => showAboutDialog(
  context: context,
  useRootNavigator: false,
  applicationName: 'ToyTown',
  applicationVersion: '$toyTownVersion · збірка 100',
  applicationIcon: const Icon(Icons.toys, size: 40),
);
