import 'package:flutter/material.dart';


class SettingsPage extends StatefulWidget {
  final String role;

  const SettingsPage({super.key, required this.role});

  @override
  State<SettingsPage> createState() => _ManagerSettingsPageState();
}

class _ManagerSettingsPageState extends State<SettingsPage> {
  bool notificationsEnabled = true;
  bool darkModeEnabled = false;
  String selectedLanguage = 'English';

  String managerName = 'John Doe';
  String username = 'john_manager';
  String phoneNumber = '+1234567890';
  String age = '35';
  String gender = 'Male';
  String email = 'john@example.com';
  ImageProvider? profileImage;

  bool _obscureCurrentPassword = true;
  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;

  bool get isManager => widget.role.toLowerCase() == 'manager';

  

@override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(
        children: [
          const ListTile(
            title: Text(
              'Account Settings',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.blue),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.person),
            title: const Text('Profile Settings'),
            onTap: _showEditProfileDialog,
          ),
          if (isManager) // Only manager can change password
            ListTile(
              leading: const Icon(Icons.lock),
              title: const Text('Change Password'),
              onTap: _showChangePasswordDialog,
            ),
          const Divider(),
          const ListTile(
            title: Text(
              'App Settings',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.blue),
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.notifications),
            title: const Text('Notifications'),
            value: notificationsEnabled,
            onChanged: (bool value) {
              setState(() {
                notificationsEnabled = value;
              });
            },
          ),
          SwitchListTile(
            secondary: const Icon(Icons.dark_mode),
            title: const Text('Dark Mode'),
            value: darkModeEnabled,
            onChanged: (bool value) {
              setState(() {
                darkModeEnabled = value;
              });
            },
          ),
          ListTile(
            leading: const Icon(Icons.language),
            title: const Text('Language'),
            trailing: DropdownButton<String>(
              value: selectedLanguage,
              onChanged: (String? newValue) {
                if (newValue != null) {
                  setState(() {
                    selectedLanguage = newValue;
                  });
                }
              },
              items: ['English', 'Spanish', 'French', 'German']
                  .map<DropdownMenuItem<String>>((value) => DropdownMenuItem(value: value, child: Text(value)))
                  .toList(),
            ),
          ),
          const Divider(),
          const ListTile(
            title: Text(
              'About',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.blue),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.info),
            title: const Text('App Version'),
            trailing: const Text('1.0.0'),
          ),
          ListTile(
            leading: const Icon(Icons.description),
            title: const Text('Terms & Conditions'),
            onTap: () {},
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip),
            title: const Text('Privacy Policy'),
            onTap: () {},
          ),
        ],
      ),
    );
  }

  void _showEditProfileDialog() {
    final nameController = TextEditingController(text: managerName);
    final usernameController = TextEditingController(text: username);
    final phoneController = TextEditingController(text: phoneNumber);
    final ageController = TextEditingController(text: age);
    final emailController = TextEditingController(text: email);
    final genderController = TextEditingController(text: gender);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Profile'),
        content: SingleChildScrollView(
          child: Column(
            children: [
              GestureDetector(
                onTap: () {
                  setState(() {
                    profileImage = const AssetImage('assets/manager_dummy.png');
                  });
                  Navigator.pop(context);
                  _showEditProfileDialog(); // re-open to refresh UI
                },
                child: CircleAvatar(
                  radius: 40,
                  backgroundImage: profileImage ?? const AssetImage('assets/placeholder.png'),
                  child: profileImage == null ? const Icon(Icons.add_a_photo) : null,
                ),
              ),
              const SizedBox(height: 12),
              TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Name')),
              TextField(controller: usernameController, decoration: const InputDecoration(labelText: 'Username'), enabled: isManager),
              TextField(controller: ageController, decoration: const InputDecoration(labelText: 'Age')),
              TextField(controller: phoneController, decoration: const InputDecoration(labelText: 'Phone Number'), enabled: isManager),
              TextField(controller: emailController, decoration: const InputDecoration(labelText: 'Email'), enabled: isManager),
              TextField(controller: genderController, decoration: const InputDecoration(labelText: 'Gender')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              setState(() {
                managerName = nameController.text;
                username = usernameController.text;
                phoneNumber = phoneController.text;
                age = ageController.text;
                email = emailController.text;
                gender = genderController.text;
              });
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }



  void _showChangePasswordDialog() {
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Change Password'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: currentPasswordController,
                  obscureText: _obscureCurrentPassword,
                  decoration: InputDecoration(
                    labelText: 'Current Password',
                    suffixIcon: IconButton(
                      icon: Icon(_obscureCurrentPassword ? Icons.visibility_off : Icons.visibility),
                      onPressed: () {
                        setState(() => _obscureCurrentPassword = !_obscureCurrentPassword);
                      },
                    ),
                  ),
                ),
                TextField(
                  controller: newPasswordController,
                  obscureText: _obscureNewPassword,
                  decoration: InputDecoration(
                    labelText: 'New Password',
                    suffixIcon: IconButton(
                      icon: Icon(_obscureNewPassword ? Icons.visibility_off : Icons.visibility),
                      onPressed: () {
                        setState(() => _obscureNewPassword = !_obscureNewPassword);
                      },
                    ),
                  ),
                ),
                TextField(
                  controller: confirmPasswordController,
                  obscureText: _obscureConfirmPassword,
                  decoration: InputDecoration(
                    labelText: 'Confirm New Password',
                    suffixIcon: IconButton(
                      icon: Icon(_obscureConfirmPassword ? Icons.visibility_off : Icons.visibility),
                      onPressed: () {
                        setState(() => _obscureConfirmPassword = !_obscureConfirmPassword);
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                // Change password logic
                Navigator.pop(context);
              },
              child: const Text('Change Password'),
            ),
          ],
        ),
      ),
    );
  }
}