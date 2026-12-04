import 'package:flutter/material.dart';

const toyTownVersion = '1.0.56';

void showToyTownVersion(BuildContext context) => showAboutDialog(
  context: context,
  useRootNavigator: false,
  applicationName: 'ToyTown',
  applicationVersion: '$toyTownVersion · збірка 66',
  applicationIcon: const Icon(Icons.toys, size: 40),
);
