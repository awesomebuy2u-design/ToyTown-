import 'package:flutter/material.dart';

const toyTownVersion = '1.0.41';

void showToyTownVersion(BuildContext context) => showAboutDialog(
  context: context,
  useRootNavigator: false,
  applicationName: 'ToyTown',
  applicationVersion: '$toyTownVersion · збірка 51',
  applicationIcon: const Icon(Icons.toys, size: 40),
);
