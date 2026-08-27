# OMRON BN50T + Alpine Linux NUT Installer

A bulletproof, fully automated installer for configuring Network UPS Tools (NUT) to manage the **OMRON BN50T** UPS on **Alpine Linux** (Tested on v3.24).

Because the default Alpine `nut` package lacks the necessary `omron` subdriver support, this script seamlessly downloads the official NUT source code, builds a custom `nutdrv_qx` driver, integrates it flawlessly into Alpine's OpenRC init system, and sets up robust automatic shutdown triggers.

## ✨ Features
* **Custom Driver Build:** Compiles the `nutdrv_qx` driver from source to ensure full compatibility with the OMRON BN50T.
* **OpenRC Native:** Bridges the compiled driver directly into Alpine's native `nut-openrc` service manager for standard background execution.
* **Safe Shutdown Timer:** Configures a 60-second delay. If the power drops, the server waits 60 seconds before initiating a graceful shutdown. If power is restored before 60 seconds, the timer cancels automatically.
* **Smart Docker Integration:** During a power failure, the script identifies *only* the currently running Docker containers, shuts them down safely, and automatically restores exactly those containers 60 seconds after the server boots back up.

## 🚀 Installation

Ensure your OMRON BN50T is connected via USB (`lsusb` should show `0590:00b4 OMRON BN50T`), then run:

```sh
sudo ./install-bn50t.sh
```

By default, the script installs in **LIVE** mode. The moment the script finishes, your server will automatically protect itself against power outages.

## 🐳 Docker Integration (Optional)

By default, the script is designed to safely handle Docker containers during a power failure. 

**How it works:**
1. When a power failure lasts 60 seconds, the script saves a list of all currently running Docker containers to `/var/log/docker-stopped-by-ups.list`.
2. It stops those containers gracefully before issuing the system `poweroff` command.
3. Upon reboot, an Alpine `local.d` background script waits 60 seconds, reads the list, and starts *only* the containers that were stopped by the UPS.

**Disabling Docker Integration:**
If you do not use Docker, or you want your init system to handle Docker teardown natively, you can easily disable this feature before running the script:
1. Open `install-bn50t.sh` in a text editor.
2. Remove or comment out the `addgroup "$NUT_USER" docker` line (around Line 88).
3. Remove or comment out the Docker logic inside the `nut-upssched-cmd` block (around Lines 224-231).
4. Delete the entire **Step 9** section (`Configure delayed Docker start on boot`) at the bottom of the script.

## 🧹 Uninstallation

To completely purge the driver, OpenRC services, and configuration files, run:

```sh
sudo ./uninstall-bn50t.sh
```

## 💾 Backups

If you want to backup your configuration state exactly as it was installed, run:

```sh
sudo ./backup-bn50t.sh
```

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
This means you can freely use, modify, and distribute this software, but the authors are not held responsible for any loss or damages arising from its use.

---
*Built to bring enterprise-grade OMRON UPS reliability to lightweight Alpine Linux servers.*
