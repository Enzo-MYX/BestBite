import 'dart:convert';
import 'package:advanced_searchable_dropdown/advanced_searchable_dropdown.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/location.dart';
import '../services/region_notifier.dart';
import '../models/region.dart';
import 'map_picker_screen.dart';

class FilterNotificationScreen extends StatefulWidget {
  const FilterNotificationScreen({super.key});

  @override
  State<FilterNotificationScreen> createState() =>
      _FilterNotificationScreenState();
}

class _FilterNotificationScreenState extends State<FilterNotificationScreen> {
  late RegionNotifier _regionNotifier;

  // Preparing to load presets from JSON
  List<PresetLocation> _presetLocations = [];
  bool _presetsLoaded = false;

  // Custom presets (stored in SharedPreferences)
  List<PresetLocation> _customPresets = [];

  final TextEditingController _distanceController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _regionNotifier = RegionNotifier.instance;
    _regionNotifier.addListener(_onRegionsChanged);
    _loadPresets(); // load from JSON file
    _loadCustomPresets(); // load custom presets from SharedPreferences
    _distanceController.text = _regionNotifier.maxDistance.toString();
  }

  @override
  void dispose() {
    _regionNotifier.removeListener(_onRegionsChanged);
    _distanceController.dispose();
    super.dispose();
  }

  void _onRegionsChanged() {
    setState(() {});
  }

  // Load presets from assets/locations.json
  Future<void> _loadPresets() async {
    try {
      final String jsonString =
      await rootBundle.loadString('assets/locations.json');
      final Map<String, dynamic> jsonMap = json.decode(jsonString);
      final List<PresetLocation> loaded = jsonMap.entries.map((entry) {
        final name = entry.key;
        final data = entry.value as Map<String, dynamic>;
        return PresetLocation(
          name: name,
          lat: data['lat']?.toDouble() ?? 0.0,
          lon: data['lon']?.toDouble() ?? 0.0,
        );
      }).toList();
      setState(() {
        _presetLocations = loaded;
        _presetsLoaded = true;
      });
    } catch (e) {
      // Fallback to a minimal set if loading fails
      setState(() {
        _presetLocations = const [
          PresetLocation(name: 'This is an error message', lat: 0.0, lon: 0.0),
        ];
        _presetsLoaded = true;
      });
    }
  }

  // Load custom presets from SharedPreferences
  Future<void> _loadCustomPresets() async {
    final prefs = await SharedPreferences.getInstance();
    final String? data = prefs.getString('customPresets');
    if (data != null) {
      try {
        final List<dynamic> list = jsonDecode(data);
        final loaded = list.map((e) {
          return PresetLocation(
            name: e['name'] as String,
            lat: e['lat'] as double,
            lon: e['lon'] as double,
          );
        }).toList();
        setState(() {
          _customPresets = loaded;
        });
      } catch (e) {
        // Ignore corrupted data
        _customPresets = [];
      }
    } else {
      _customPresets = [];
    }
  }

  // Save custom presets to SharedPreferences
  Future<void> _saveCustomPresets() async {
    final prefs = await SharedPreferences.getInstance();
    final list = _customPresets.map((p) => {
      'name': p.name,
      'lat': p.lat,
      'lon': p.lon,
    }).toList();
    await prefs.setString('customPresets', jsonEncode(list));
  }

  // Add a custom preset
  void _addCustomPreset(String name, double lat, double lon) {
    // Check if name already exists in custom presets, overwrites if existing
    final existingCustomIndex =
    _customPresets.indexWhere((p) => p.name == name);
    if (existingCustomIndex != -1) {
      _customPresets.removeAt(existingCustomIndex);
    }
    _customPresets.add(PresetLocation(name: name, lat: lat, lon: lon));
    _saveCustomPresets();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final regions = _regionNotifier.regions;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Notification Settings"),
        actions: [
          // Reload button
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(() {}),
          ),
          // Clear all button
          IconButton(
            icon: const Icon(Icons.delete_sweep),
            onPressed: regions.isEmpty
                ? null
                : () => _showClearConfirmation(context, _regionNotifier),
          ),
        ],
      ),
      body: Column(
        children: [
          Card(
            margin: const EdgeInsets.all(12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Notify buffets near me',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Text('Enable'),
                      Switch(value: _regionNotifier.rtlEnabled,
                          onChanged: (value) {_regionNotifier.setRTLEnabled(value);
                          }),
                      const SizedBox(width: 16),
                      Expanded(
                        child: TextFormField(
                          controller: _distanceController,
                          decoration: const InputDecoration(
                            labelText: 'Radius (meters)',
                            border: OutlineInputBorder(),
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true
                          ),
                          enabled: _regionNotifier.rtlEnabled,
                          onChanged: (value) {
                            final parsed = double.tryParse(value);
                            if (parsed != null) {
                              _regionNotifier.setMaxDistance(parsed);
                            }
                          },
                        ),
                      )
                    ],
                  )
                ],
              ),
            ),
          ),
          Expanded(
            child: regions.isEmpty
                ? const Center(
              child: Text(
                'No regions defined.\nTap + to add one.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16),
              ),
            )
                : ListView.builder(
              itemCount: regions.length,
              itemBuilder: (context, index) {
                final region = regions[index];
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: ListTile( // Title: show name if preset, else coordinates
                    title: region.isPreset
                        ? Text(
                      region.name!,
                      style: const TextStyle(fontSize: 14),
                    )
                        : Text(
                      'Lat: ${region.lat.toStringAsFixed(4)}, '
                          'Lon: ${region.lon.toStringAsFixed(4)}',
                      style: const TextStyle(fontSize: 14),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ), // Subtitle: show name for non-preset regions
                    subtitle: (!region.isPreset && region.name != null)
                        ? Row(
                      children: [
                        const Icon(Icons.location_on, size: 16),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${region.name}',
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ), // I wanted to add a bit more in subtitles but there isn't enough length
                      ],
                    )
                        : null,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Editable radius chip
                        GestureDetector(
                          onTap: () => _showEditRadiusDialog(
                              context, _regionNotifier, index, region.radius),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.blue.shade300),
                            ),
                            child: Text(
                              '${region.radius.toStringAsFixed(0)} m',
                              style: const TextStyle(
                                color: Colors.blue,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.red),
                          onPressed: () {
                            _regionNotifier.removeRegionAt(index);
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddRegionDialog(context, _regionNotifier),
        child: const Icon(Icons.add),
      ),
    );
  }

  // ----- Add Region Dialog (with manual / preset toggle) -----
  void _showAddRegionDialog(BuildContext context, RegionNotifier notifier) {
    // Controllers
    final nameController = TextEditingController();
    final latController = TextEditingController();
    final lonController = TextEditingController();
    final radiusController = TextEditingController();

    // State for toggle
    InputMode inputMode = InputMode.manual;
    PresetLocation? selectedPreset;

    final formKey = GlobalKey<FormState>();

    bool presetJustCreated = false;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {

            // Helper to enable/disable the "Save as Preset" button
            bool canCreatePreset() {
              return nameController.text.isNotEmpty &&
                  latController.text.isNotEmpty &&
                  lonController.text.isNotEmpty &&
                  !presetJustCreated;
            }

            // Reset the "just created" flag when any of the three fields change
            void _resetPresetFlag() {
              setState(() {
                presetJustCreated = false;
              });
            }

            void _selectCustomPreset(PresetLocation preset) {
              setState(() {
                selectedPreset = preset;
                latController.text = preset.lat.toString();
                lonController.text = preset.lon.toString();
              });
            }

            void _confirmDeleteCustomPreset(int index) {
              showDialog(
                context: context,
                builder: (deleteContext) {
                  return AlertDialog(
                    title: const Text('Delete Custom Preset'),
                    content: Text(
                        'Are you sure you want to delete "${_customPresets[index].name}"?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(deleteContext),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            final removed = _customPresets[index];
                            _customPresets.removeAt(index);
                            if (selectedPreset == removed) {
                              selectedPreset = null;
                            }
                            _saveCustomPresets();
                          });
                          Navigator.pop(deleteContext);
                        },
                        child: const Text('Delete', style: TextStyle(color: Colors.red)),
                      ),
                    ],
                  );
                },
              );
            }

            LatLng? pickedLocation;
            final locationService = Location();
            void _getCurrentLocation() async {
              try {
                Position position = await locationService.getCurrentPosition();
                setState(() {
                  pickedLocation = LatLng(position.latitude, position.longitude);
                  latController.text = position.latitude.toString();
                  lonController.text = position.longitude.toString();
                  _resetPresetFlag();
                });
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Failed to get location: $e')),
                );
              }
            }
            return AlertDialog(
              title: const Text('Add Region'),
              content: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Toggle between Manual and Preset
                      SegmentedButton<InputMode>(
                        segments: const [
                          ButtonSegment(
                            value: InputMode.manual,
                            label: Text('Manual'),
                            icon: Icon(Icons.edit),
                          ),
                          ButtonSegment(
                            value: InputMode.preset,
                            label: Text('Preset'),
                            icon: Icon(Icons.list),
                          ),
                        ],
                        selected: {inputMode},
                        onSelectionChanged: (newSelection) {
                          setState(() {
                            inputMode = newSelection.first;
                            // Clear controllers/preset when switching
                            if (inputMode == InputMode.manual) {
                              selectedPreset = null;
                            } else {
                              latController.clear();
                              lonController.clear();
                              nameController.clear();
                            }
                          });
                        },
                      ),
                      const SizedBox(height: 16),

                      // Input fields based on mode
                      if (inputMode == InputMode.manual) ...[
                        TextFormField(
                          controller: latController,
                          decoration: const InputDecoration(labelText: 'Latitude'),
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          validator: (value) {
                            if (value == null || value.isEmpty) return 'Required';
                            if (double.tryParse(value) == null)
                              return 'Invalid number';
                            return null;
                          },
                          onChanged: (_) => _resetPresetFlag(),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: lonController,
                          decoration: const InputDecoration(labelText: 'Longitude'),
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          validator: (value) {
                            if (value == null || value.isEmpty) return 'Required';
                            if (double.tryParse(value) == null)
                              return 'Invalid number';
                            return null;
                          },
                          onChanged: (_) => _resetPresetFlag(),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: nameController,
                          decoration: const InputDecoration(
                              labelText: 'Name (optional)'),
                          onChanged: (_) => _resetPresetFlag(),
                        ),
                        const SizedBox(height: 16),

                        // "Save as Preset" Button
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: canCreatePreset()
                                    ? () {
                                  final name = nameController.text.trim();
                                  final lat = double.parse(latController.text);
                                  final lon = double.parse(lonController.text);
                                  _addCustomPreset(name, lat, lon);
                                  setState(() {
                                    presetJustCreated = true;
                                  });
                                }
                                    : null,
                                icon: const Icon(Icons.save),
                                label: Text(
                                    presetJustCreated
                                        ? 'Saved!'
                                        : 'Save as Preset'
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: presetJustCreated
                                      ? Colors.green.shade100
                                      : Colors.orange.shade100,
                                  foregroundColor: presetJustCreated
                                      ? Colors.green.shade800
                                      : Colors.orange.shade800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _getCurrentLocation,
                                icon: const Icon(Icons.gps_fixed),
                                label: const Text('Fetch location'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue.shade100,
                                  foregroundColor: Colors.blue.shade800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (presetJustCreated)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text(
                              'Preset saved successfully!',
                              style: TextStyle(
                                color: Colors.green,
                                fontWeight: FontWeight.bold,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () async {
                                  final result = await Navigator.push<LatLng>(
                                    context,
                                    MaterialPageRoute(builder: (_) => const MapPickerScreen()),
                                  );
                                  if (result != null) {
                                    setState(() {
                                      pickedLocation = result;
                                      latController.text = result.latitude.toString();
                                      lonController.text = result.longitude.toString();
                                      _resetPresetFlag();
                                    });
                                  }
                                },
                                icon: const Icon(Icons.map),
                                label: const Text('Select on map'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.green.shade100,
                                  foregroundColor: Colors.green.shade800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (pickedLocation != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: Text(
                              'Picked: ${pickedLocation!.latitude.toStringAsFixed(4)}, '
                                  '${pickedLocation!.longitude.toStringAsFixed(4)}',
                              style: const TextStyle(color: Colors.green, fontSize: 12),
                            ),
                          ),
                      ] else ...[
                        // Preset loader, now with searchable dropdown
                        if (!_presetsLoaded)
                          const Padding(
                            padding: EdgeInsets.all(8.0),
                            child: CircularProgressIndicator(),
                          )
                        else
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SearchableDropDown(
                                menuList: [
                                  // System presets
                                  ..._presetLocations.map((loc) {
                                    return SearchableDropDownItem(
                                      label: loc.name,
                                      value: loc,
                                    );
                                  }),
                                  // Custom presets (marked with a prefix)
                                  ..._customPresets.map((loc) {
                                    return SearchableDropDownItem(
                                      label: '[Custom] ${loc.name}',
                                      value: loc,
                                    );
                                  }),
                                ],
                                value: selectedPreset,
                                hintText: "Search for a location...",
                                onSelected: (item) {
                                  setState(() {
                                    selectedPreset = item.value;
                                    if (selectedPreset != null) {
                                      latController.text = selectedPreset!.lat.toString();
                                      lonController.text = selectedPreset!.lon.toString();
                                    }
                                  });
                                },
                              ),
                              const SizedBox(height: 12),

                              // Collapsible custom presets list
                              if (_customPresets.isNotEmpty)
                                ExpansionTile(
                                  title: Text(
                                    'Your Custom Presets (${_customPresets.length})',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14),
                                  ),
                                  initiallyExpanded: false,
                                  children: [
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      children: List.generate(
                                          _customPresets.length, (index) {
                                        final preset = _customPresets[index];
                                        // Custom chip with clickable label and separate delete button
                                        return Container(
                                          decoration: BoxDecoration(
                                            color: Colors.blue.shade50,
                                            borderRadius:
                                            BorderRadius.circular(20),
                                            border: Border.all(color: Colors.blue.shade300),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 4, vertical: 2),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              // Clickable label area
                                              InkWell(
                                                onTap: () => _selectCustomPreset(preset),
                                                borderRadius:
                                                BorderRadius.circular(20),
                                                child: Padding(
                                                  padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4),
                                                  child: ConstrainedBox(
                                                    constraints: const BoxConstraints(maxWidth: 180),
                                                    child: Text(
                                                      preset.name,
                                                      style: const TextStyle(fontSize: 14),
                                                      overflow: TextOverflow.ellipsis,
                                                      maxLines: 1,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              IconButton(
                                                icon: const Icon(Icons.close, size: 18, color: Colors.red),
                                                padding: EdgeInsets.zero,
                                                constraints: const BoxConstraints(),
                                                onPressed: () {
                                                  _confirmDeleteCustomPreset(index);
                                                },
                                                tooltip: 'Delete preset',
                                              ),
                                            ],
                                          ),
                                        );
                                      }),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                      ],

                      const SizedBox(height: 12),

                      // Radius input - common for both modes
                      TextFormField(
                        controller: radiusController,
                        decoration: const InputDecoration(
                          labelText: 'Radius (meters)',
                          border: OutlineInputBorder(),
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        validator: (value) {
                          if (value == null || value.isEmpty) return 'Required';
                          if (double.tryParse(value) == null)
                            return 'Invalid number';
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      double lat, lon, radius;
                      String? name;
                      if (inputMode == InputMode.manual) {
                        lat = double.parse(latController.text);
                        lon = double.parse(lonController.text);
                        name = nameController.text.isEmpty
                            ? null
                            : nameController.text;
                      } else {
                        if (selectedPreset == null) {
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            const SnackBar(
                                content:
                                Text('Please select a preset location')),
                          );
                          return;
                        }
                        lat = selectedPreset!.lat;
                        lon = selectedPreset!.lon;
                        name = selectedPreset!.name; // store the preset name
                      }
                      radius = double.parse(radiusController.text);
                      notifier.addRegion(Region(
                        lat: lat,
                        lon: lon,
                        radius: radius,
                        name: name,
                        isPreset: inputMode == InputMode.preset,
                      ));
                      Navigator.pop(dialogContext);
                    }
                  },
                  child: const Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // Status editing dialogue
  void _showEditRadiusDialog(
      BuildContext context,
      RegionNotifier notifier,
      int index,
      double currentRadius,
      ) {
    final controller = TextEditingController(text: currentRadius.toString());
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Edit Radius'),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: controller,
              decoration: const InputDecoration(
                labelText: 'New radius (meters)',
                border: OutlineInputBorder(),
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: (value) {
                if (value == null || value.isEmpty) return 'Required';
                if (double.tryParse(value) == null) return 'Invalid number';
                return null;
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  final newRadius = double.parse(controller.text);
                  notifier.updateRadius(index, newRadius);
                  Navigator.pop(dialogContext);
                }
              },
              child: const Text('Update'),
            ),
          ],
        );
      },
    );
  }

  // Confirmation dialog before clearing all
  void _showClearConfirmation(BuildContext context, RegionNotifier notifier) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Clear All Regions'),
          content: const Text('Are you sure you want to remove all regions?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                notifier.clearRegions();
                Navigator.pop(dialogContext);
              },
              child: const Text('Clear All', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }
}

// Helper classes
enum InputMode { manual, preset }

class PresetLocation {
  final String name;
  final double lat;
  final double lon;

  const PresetLocation({required this.name, required this.lat, required this.lon});
}