import 'package:flutter/material.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/api_service.dart';
import '../../main.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Map<String, dynamic>? user;
  bool locationEnabled = true;
  bool isLoading = false;
  String? tempState;
  String? tempLga;

  @override
  void initState() {
    super.initState();
    loadUser();
  }

  Future<void> _handleLocationUpdate() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    if (permission == LocationPermission.deniedForever) return;

    if (!mounted) return;
    setState(() => isLoading = true);

    try {
      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);

      List<Placemark> placemarks =
          await placemarkFromCoordinates(position.latitude, position.longitude);

      Placemark place = placemarks.first;

      if (!mounted) return;
      setState(() {
        tempState = place.administrativeArea ?? "";
        tempLga = place.locality ?? place.subAdministrativeArea ?? "";
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Location detected")),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Could not detect your location. Please try again.")),
        );
      }
    }

    if (mounted) setState(() => isLoading = false);
  }

  Future<void> loadUser() async {
    final savedUser = await AuthService.getUser();
    if (!mounted) return;
    setState(() => user = savedUser);
  }

  Future<void> pickAndUploadImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    final token = await AuthService.getToken();
    if (token == null || !mounted) return;

    setState(() => isLoading = true);

    try {
      await ApiService.uploadProfileImage(token, picked.path);

      final newProfile = await ApiService.getProfile(token);
      await AuthService.saveUser(newProfile);

      if (!mounted) return;
      setState(() => user = newProfile);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Profile image updated")),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }

    if (mounted) setState(() => isLoading = false);
  }

  Future<void> editField(String key) async {
    final controller =
        TextEditingController(text: user![key]?.toString() ?? "");

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text("Edit ${key == "full_name" ? "Name" : "Email"}"),
        content: TextField(
          controller: controller,
        ),
        actions: [
          ElevatedButton(
            onPressed: () async {
              final token = await AuthService.getToken();
              if (token == null) return;

              final value = controller.text.trim();
              if (value.isEmpty) return;

              if (!context.mounted) return;
              Navigator.pop(context);
              if (!mounted) return;
              setState(() => isLoading = true);

              try {
                // Previously this only showed a message – nothing was saved.
                await ApiService.updateProfile(
                  token,
                  key == "full_name" ? value : null,
                  key == "email" ? value : null,
                );

                final newProfile = await ApiService.getProfile(token);
                await AuthService.saveUser(newProfile);

                if (!mounted) return;
                setState(() => user = newProfile);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Profile updated successfully")),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(e.toString().replaceFirst("Exception: ", ""))),
                );
              }

              if (mounted) setState(() => isLoading = false);
            },
            child: const Text("Save"),
          )
        ],
      ),
    );
  }

  Future<void> changePasswordDialog() async {
    final oldController = TextEditingController();
    final newController = TextEditingController();

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Change Password"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: oldController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: "Old Password",
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: newController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: "New Password",
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () async {
              final token = await AuthService.getToken();
              if (token == null) return;

              if (!context.mounted) return;
              Navigator.pop(context);
              if (!mounted) return;
              setState(() => isLoading = true);

              try {
                await ApiService.changePassword(
                  token,
                  oldController.text,
                  newController.text,
                );

                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text("Password updated successfully")),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(e.toString().replaceFirst("Exception: ", ""))),
                );
              }

              if (mounted) setState(() => isLoading = false);
            },
            child: const Text("Update"),
          )
        ],
      ),
    );
  }

  void logoutDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Would you like to log out?"),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0BBAF9),
                foregroundColor: Colors.white),
            onPressed: () async {
              await AuthService.logout();
              if (mounted) {
                Navigator.pushNamedAndRemoveUntil(
                    context, '/home', (route) => false);
              }
            },
            child: const Text("Yes"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("No"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bool isAgent = user?["role"] == 3;

    if (user == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Settings"),
      ),
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ListView(
              children: [
                const SizedBox(height: 20),

                /// PROFILE IMAGE
                Center(
                  child: GestureDetector(
                    onTap: pickAndUploadImage,
                    child: CircleAvatar(
                      radius: 45,
                      backgroundColor: colors.primary,
                      backgroundImage: user!["profile_image"] != null &&
                              user!["profile_image"].toString().isNotEmpty
                          ? NetworkImage(
                              "https://dis-naija.com${user!["profile_image"]}",
                            )
                          : null,
                      child: user!["profile_image"] == null ||
                              user!["profile_image"].toString().isEmpty
                          ? Icon(Icons.camera_alt,
                              size: 35, color: colors.onPrimary)
                          : null,
                    ),
                  ),
                ),

                const SizedBox(height: 30),

                Text("Account Settings", style: theme.textTheme.titleMedium),

                const SizedBox(height: 20),

                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: const Text("Your name"),
                  subtitle: Text(user!["full_name"] ?? ""),
                  trailing: const Icon(Icons.edit),
                  onTap: () => editField("full_name"),
                ),

                ListTile(
                  leading: const Icon(Icons.email_outlined),
                  title: const Text("Email"),
                  subtitle: Text(user!["email"] ?? ""),
                  trailing: const Icon(Icons.edit),
                  onTap: () => editField("email"),
                ),

                ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: const Text("Change Password"),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  onTap: changePasswordDialog,
                ),

                if (isAgent)
                  ListTile(
                    leading: const Icon(Icons.badge_outlined),
                    title: const Text("Agent ID"),
                    subtitle: Text("#ID${user?["id"] ?? ""}"),
                  ),

                const SizedBox(height: 25),

                Text("System Settings", style: theme.textTheme.titleMedium),

                SwitchListTile(
                  value: locationEnabled,
                  onChanged: (value) async {
                    setState(() => locationEnabled = value);

                    if (value) {
                      await _handleLocationUpdate();
                    }
                  },
                  activeThumbColor: const Color(0xFF0BBAF9), // thumb color
                  activeTrackColor: const Color(0xFF0BBAF9)
                      .withValues(alpha: 0.4), // track color
                  title: const Text("Allow Location Access"),
                ),
                if (isAgent)
                  ListTile(
                    leading: const Icon(Icons.location_on_outlined),
                    title: const Text("Registered Location"),
                    subtitle: Text(
                        "${tempLga ?? user?["lga_name"] ?? ""}, ${tempState ?? user?["state_name"] ?? ""}"),
                  ),

                SwitchListTile(
                  value: theme.brightness == Brightness.dark,
                  onChanged: (_) {
                    AmenaApp.of(context).toggleTheme();
                  },
                  title: const Text("Light / Dark Mode"),
                ),

                const SizedBox(height: 30),

                SizedBox(
                  height: 55,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0BBAF9),
                        foregroundColor: Colors.white),
                    onPressed: logoutDialog,
                    child: const Text("Log out"),
                  ),
                ),

                const SizedBox(height: 15),

                OutlinedButton(
                  onPressed: () {
                    Navigator.pushNamed(context, '/login');
                  },
                  child: const Text("Add another account"),
                ),

                const SizedBox(height: 40),
              ],
            ),
          ),

          /// LOADING OVERLAY
          if (isLoading)
            Container(
              color: colors.scrim.withValues(alpha: 0.5),
              child: const Center(
                child: CircularProgressIndicator(),
              ),
            ),
        ],
      ),
    );
  }
}
