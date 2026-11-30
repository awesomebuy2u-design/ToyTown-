import 'package:flutter/material.dart';

const toyTownVersion = '1.0.33';

void showToyTownVersion(BuildContext context) => showAboutDialog(
  context: context,
  useRootNavigator: false,
  applicationName: 'ToyTown',
  applicationVersion: '$toyTownVersion · збірка 43',
  applicationIcon: const Icon(Icons.toys, size: 40),
);
