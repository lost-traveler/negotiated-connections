import Foundation
import IOKit
import DiskArbitration

struct ExternalDrive: Identifiable {
    let id: UInt64
    let displayName: String
    let connectionType: String
}

enum DriveMonitor {
    private static let excludedInterconnects: Set<String> = [
        "Disk Image",
        "Virtual Interface"
    ]

    static func fetchExternalDrives() -> [ExternalDrive] {
        guard let session = DASessionCreate(kCFAllocatorDefault) else {
            return []
        }

        let volumeMap = mapMountedVolumesToBlockDevices(session: session)
        var drivesByEntryID: [UInt64: ExternalDrive] = [:]

        guard let matching = IOServiceMatching("IOBlockStorageDevice") else {
            return []
        }

        var iterator: io_iterator_t = 0
        let kr = IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator)
        guard kr == KERN_SUCCESS else {
            return []
        }
        defer { IOObjectRelease(iterator) }

        var service = IOIteratorNext(iterator)
        while service != 0 {
            defer {
                IOObjectRelease(service)
                service = IOIteratorNext(iterator)
            }

            guard let protocolDict = propertyDictionary(for: service, key: "Protocol Characteristics") else {
                continue
            }

            let location = (protocolDict["Physical Interconnect Location"] as? String) ?? ""
            let interconnect = (protocolDict["Physical Interconnect"] as? String) ?? ""

            guard location.caseInsensitiveCompare("External") == .orderedSame else {
                continue
            }

            guard !interconnect.isEmpty,
                  !excludedInterconnects.contains(where: { $0.caseInsensitiveCompare(interconnect) == .orderedSame }) else {
                continue
            }

            if isVirtualDiskImage(service: service) {
                continue
            }

            var entryID: UInt64 = 0
            guard IORegistryEntryGetRegistryEntryID(service, &entryID) == KERN_SUCCESS else {
                continue
            }

            let connectionType = resolveConnectionType(interconnect: interconnect, service: service)
            let mountedNames = volumeMap[entryID] ?? []
            let displayName: String

            if !mountedNames.isEmpty {
                displayName = mountedNames.sorted().joined(separator: ", ")
            } else if let hardwareName = extractHardwareName(from: service) {
                displayName = hardwareName
            } else if let bsdName = findRootBSDName(under: service) {
                displayName = bsdName
            } else {
                displayName = NSLocalizedString("unknown_drive", comment: "Fallback name for an unnamed external drive")
            }

            drivesByEntryID[entryID] = ExternalDrive(
                id: entryID,
                displayName: displayName,
                connectionType: connectionType
            )
        }

        return drivesByEntryID.values.sorted {
            $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending
        }
    }

    // MARK: - Connection Type Resolution

    private static func resolveConnectionType(interconnect: String, service: io_registry_entry_t) -> String {
        guard interconnect.caseInsensitiveCompare("PCI-Express") == .orderedSame else {
            return interconnect
        }

        var hasUSB4 = false
        var hasThunderbolt = false
        var current = service
        IOObjectRetain(current)

        while true {
            var parent: io_registry_entry_t = 0
            let result = IORegistryEntryGetParentEntry(current, kIOServicePlane, &parent)
            IOObjectRelease(current)
            if result != KERN_SUCCESS || parent == 0 {
                break
            }

            let name = registryEntryName(parent).lowercased()
            let className = serviceClassName(parent).lowercased()

            if name.contains("usb4") || className.contains("usb4") || hasUSB4Property(parent) {
                hasUSB4 = true
            }
            if name.contains("thunderbolt") || className.contains("thunderbolt") || name.contains("tbt") || hasThunderboltProperty(parent) {
                hasThunderbolt = true
            }

            current = parent
        }

        if hasUSB4 && hasThunderbolt {
            return "PCI-Express (Thunderbolt / USB4)"
        } else if hasUSB4 {
            return "PCI-Express (USB4)"
        } else if hasThunderbolt {
            return "PCI-Express (Thunderbolt)"
        } else {
            return "PCI-Express"
        }
    }

    private static func hasUSB4Property(_ entry: io_registry_entry_t) -> Bool {
        if let properties = copyAllProperties(for: entry) {
            for (key, value) in properties {
                let keyLower = key.lowercased()
                if keyLower.contains("usb4") {
                    return true
                }
                if let str = value as? String, str.lowercased().contains("usb4") {
                    return true
                }
            }
        }
        return false
    }

    private static func hasThunderboltProperty(_ entry: io_registry_entry_t) -> Bool {
        if let properties = copyAllProperties(for: entry) {
            for (key, value) in properties {
                let keyLower = key.lowercased()
                if keyLower.contains("thunderbolt") || keyLower == "pci-tunnel" || keyLower.contains("tunneling") {
                    return true
                }
                if let str = value as? String, str.lowercased().contains("thunderbolt") {
                    return true
                }
            }
        }
        return false
    }

    // MARK: - Mounted Volumes Mapping

    private static func mapMountedVolumesToBlockDevices(session: DASession) -> [UInt64: [String]] {
        var result: [UInt64: [String]] = [:]

        let keys: [URLResourceKey] = [.volumeNameKey, .volumeIsInternalKey, .volumeIsBrowsableKey]
        guard let urls = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: keys,
            options: [.skipHiddenVolumes]
        ) else {
            return result
        }

        for url in urls {
            guard let values = try? url.resourceValues(forKeys: Set(keys)),
                  values.volumeIsInternal != true,
                  let volumeName = values.volumeName,
                  !volumeName.isEmpty else {
                continue
            }

            guard let disk = DADiskCreateFromVolumePath(kCFAllocatorDefault, session, url as CFURL),
                  let bsdCString = DADiskGetBSDName(disk) else {
                continue
            }

            let bsdName = String(cString: bsdCString)
            guard let matching = IOBSDNameMatching(kIOMainPortDefault, 0, bsdName) else {
                continue
            }

            let media = IOServiceGetMatchingService(kIOMainPortDefault, matching)
            guard media != 0 else {
                continue
            }
            defer { IOObjectRelease(media) }

            guard let blockDeviceID = findAncestorBlockDeviceID(from: media) else {
                continue
            }

            if result[blockDeviceID]?.contains(volumeName) != true {
                result[blockDeviceID, default: []].append(volumeName)
            }
        }

        return result
    }

    private static func findAncestorBlockDeviceID(from entry: io_registry_entry_t) -> UInt64? {
        var current = entry
        IOObjectRetain(current)

        while true {
            if IOObjectConformsTo(current, "IOBlockStorageDevice") != 0 {
                var entryID: UInt64 = 0
                let ok = IORegistryEntryGetRegistryEntryID(current, &entryID) == KERN_SUCCESS
                IOObjectRelease(current)
                return ok ? entryID : nil
            }

            var parent: io_registry_entry_t = 0
            let kr = IORegistryEntryGetParentEntry(current, kIOServicePlane, &parent)
            IOObjectRelease(current)
            if kr != KERN_SUCCESS || parent == 0 {
                return nil
            }
            current = parent
        }
    }

    // MARK: - Helpers

    private static func isVirtualDiskImage(service: io_registry_entry_t) -> Bool {
        let className = serviceClassName(service).lowercased()
        if className.contains("diskimage") || className.contains("iohdi") || className.contains("virtual") {
            return true
        }
        return false
    }

    private static func extractHardwareName(from service: io_registry_entry_t) -> String? {
        guard let deviceDict = propertyDictionary(for: service, key: "Device Characteristics") else {
            return nil
        }

        let vendor = (deviceDict["Vendor Name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let product = (deviceDict["Product Name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        let combined = [vendor, product].filter { !$0.isEmpty }.joined(separator: " ")
        return combined.isEmpty ? nil : combined
    }

    private static func findRootBSDName(under service: io_registry_entry_t) -> String? {
        var iterator: io_iterator_t = 0
        guard IORegistryEntryCreateIterator(
            service,
            kIOServicePlane,
            IOOptionBits(kIORegistryIterateRecursively),
            &iterator
        ) == KERN_SUCCESS else {
            return nil
        }
        defer { IOObjectRelease(iterator) }

        var child = IOIteratorNext(iterator)
        while child != 0 {
            defer {
                IOObjectRelease(child)
                child = IOIteratorNext(iterator)
            }

            if IOObjectConformsTo(child, "IOMedia") != 0,
               let whole = copyProperty(for: child, key: "Whole") as? Bool,
               whole,
               let bsdName = copyProperty(for: child, key: "BSD Name") as? String {
                return bsdName
            }
        }

        return nil
    }

    private static func propertyDictionary(for entry: io_registry_entry_t, key: String) -> [String: Any]? {
        copyProperty(for: entry, key: key) as? [String: Any]
    }

    private static func copyProperty(for entry: io_registry_entry_t, key: String) -> Any? {
        IORegistryEntryCreateCFProperty(entry, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
    }

    private static func copyAllProperties(for entry: io_registry_entry_t) -> [String: Any]? {
        var properties: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(entry, &properties, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let dict = properties?.takeRetainedValue() as? [String: Any] else {
            return nil
        }
        return dict
    }

    private static func registryEntryName(_ entry: io_registry_entry_t) -> String {
        var nameBuffer = [CChar](repeating: 0, count: 128)
        let kr = IORegistryEntryGetName(entry, &nameBuffer)
        guard kr == KERN_SUCCESS else { return "" }
        return String(cString: nameBuffer)
    }

    private static func serviceClassName(_ entry: io_registry_entry_t) -> String {
        guard let cfClass = IOObjectCopyClass(entry)?.takeRetainedValue() else {
            return ""
        }
        return cfClass as String
    }
}
