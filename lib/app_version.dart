import 'package:flutter/material.dart';

const toyTownVersion = '1.0.80';

void showToyTownVersion(BuildContext context) => showAboutDialog(
  context: context,
  useRootNavigator: false,
  applicationName: 'ToyTown',
  applicationVersion: '$toyTownVersion · збірка 90',
  applicationIcon: const Icon(Icons.toys, size: 40),
);
