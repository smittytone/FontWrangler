/*
 *  MasterViewControllerFonts.swift
 *  Fontismo
 *
 *  Created by Tony Smith on 17/03/2024.
 *  Copyright © 2026 Tony Smith. All rights reserved.
 */

import UIKit


extension MasterViewController  {

    // MARK: - Font List Management Functions

    /**
     Load in the default list of available fonts and then sort it A-Z.

     This list is stored in the main bundle.
     */
    internal func loadDefaults() {
        
        let fm = FileManager.default
        let defaultFontsPath = self.BUNDLE_PATH + FONTISMO_CONSTANTS.FONT_DEFAULTS_FILENAME
        var fontDictionary: [String: Any] = [:]
        
        if fm.fileExists(atPath: defaultFontsPath) {
            do {
                let fileData = try Data(contentsOf: URL(fileURLWithPath: defaultFontsPath))
                fontDictionary = try JSONSerialization.jsonObject(with: fileData, options: []) as! [String: Any]
            } catch {
                NSLog("[ERROR] can't load defaults: \(error.localizedDescription) - loadDefaults()")
                self.showAlert("Sorry!", "Fontismo’s default font list can’t be loaded — it has become damaged. Please reinstall the app.")
                return
            }
            
            // Extract the data into UserFont instances
            let fonts = fontDictionary["fonts"] as! [Any]
            for font in fonts {
                let aFont = font as! [String:String]
                let newFont = UserFont()
                let flag = aFont["new"] ?? ""
                newFont.isNew = (flag == "true")
                newFont.name = aFont["name"] ?? ""
                newFont.psname = aFont["name"] ?? ""
                newFont.path = aFont["path"] ?? "ttf"
                newFont.tag = aFont["tag"] ?? ""
                
                // FROM 2.0.0
                let serifFlag = aFont["serif"] ?? "true"
                newFont.isSerif = (serifFlag == "true")
                newFont.style = aFont["class"] ?? "Unknown"
                newFont.creator = aFont["creator"]
                newFont.familyName = aFont["fname"] ?? ""
                
                self.fonts.append(newFont)
            }
            
            // Sort the list
            self.sortFonts()
        } else {
            NSLog("[ERROR] can't load defaults - loadDefaults()")
            self.showAlert("Error", "Sorry, the default font list is missing — Fontismo has become damaged. Please reinstall the app.")
        }
    }


    /**
     Update and display the list of available fonts that the app knows about and is managing.

     This is the called when the app comes into the foreground
     and when `viewWillAppear()` is callled.
     */
    internal func initializeFontList() {

        // Load the saved list from disk
        // NOTE If nothing is loaded from disk, 'self.fonts' will be the defaults
        loadFontList()
        
        // Determing the font families available in the font list
        setFontFamilies()

        // Double-check what's installed and what isn't and
        // update the fonts' status
        // NOTE This will save the list always
        updateFontList()
    }


    /**
     Load in the persisted font list, if it is present.
     */
    internal func loadFontList() {

        if !self.isFontListLoaded {
            // Get the path to the list file
            let loadPath = self.DOCS_PATH + FONTISMO_CONSTANTS.FONT_LIST_SUB_PATH
            
            if FileManager.default.fileExists(atPath: loadPath) {
                // Create an array of UserFont instances to hold the loaded data
                var loadedFonts = [UserFont]()

                do {
                    // FROM 1.2.2
                    // Replace deprecated calls for NSCoding with Codable
                    let data = try Data(contentsOf: URL(fileURLWithPath: loadPath))
                    let decoder = PropertyListDecoder()
                    loadedFonts = try decoder.decode([UserFont].self, from: data)
                } catch {
                    // Font list is damaged in some way - remove it and warn the user
                    NSLog("[ERROR] Could not font load list file: \(error.localizedDescription) - loadFontList()")

                    do {
                        try FileManager.default.removeItem(atPath: loadPath)
                    } catch {
                        NSLog("[ERROR] Could not delete damaged font list file: \(error.localizedDescription) - loadFontList()")
                    }

                    return
                }

                if loadedFonts.count > 0 {
                    // We loaded in some valid data so set it as the primary store
                    // NOTE This must come before any other font addition/removal code
                    //      because it resets 'self.fonts'
#if DEBUG
                    // Check sizes in case we are updating from an old version and therefore the defaults will
                    // be larger than the loaded file. BUT we need to port across status values!
                    if loadedFonts.count != self.fonts.count {
                        print("\(self.fonts.count - loadedFonts.count) new fonts added to defaults")
                    }
#endif
                    // Update the fonts collection (build from defaults.json) using values loaded
                    // NOTE This should mean that changes in defaults.json should be preserved.
                    for font in self.fonts {
                        for loadedFont in loadedFonts {
                            // Compare file names when looking for added fonts
                            if loadedFont.name == font.name {
                                font.isInstalled = loadedFont.isInstalled
                                font.isDownloaded = loadedFont.isDownloaded
                                break
                            }
                        }
                    }
                    
                    // Store it
                    // self.saveFontList()
                    self.isFontListLoaded = true
                }
            } else {
                // NOTE If the file doesn't exist, we use the defaults we previously loaded
                // TODO Should this be an error we expose to the user?
                if self.fonts.count == 0 {
                    // Use the defaults if there's no font list in place
                    self.showAlert("Sorry!", "Fontismo’s default font list can’t be loaded — the app may have become damaged. Please reinstall it.")
                    return
                }
                
                // Save the defaults to the fontlist
                self.saveFontList()
            }
        }
    }


    /**
     Persist the app's font database.
     */
    internal func saveFontList() {

        // The app is going into the background or closing, so save the list of devices
        let savePath = self.DOCS_PATH + FONTISMO_CONSTANTS.FONT_LIST_SUB_PATH

        do {
            // Try to encode the object to data and then try to write out the data
            // FROM 1.2.2 replace deprecated calls for NSCoding with Codable
            let encoder = PropertyListEncoder()
            encoder.outputFormat = .binary
            let data = try encoder.encode(self.fonts)
            try data.write(to: URL(fileURLWithPath: savePath))
#if DEBUG
            // Also save a JSON file for easy checking during debugging
            let jsonEncoder = JSONEncoder()
            let jsonData = try jsonEncoder.encode(self.fonts)
            try jsonData.write(to: URL(fileURLWithPath: savePath + ".json"))
            print("Font state saved \(savePath).json")
#endif
        } catch {
            NSLog("[ERROR] Can't write font file: \(error.localizedDescription) - saveFontList()")
            self.showAlert("Error", "Sorry, Fontismo can’t access internal storage. It may have been damaged or mis-installed. Please re-installed from the App Store.")
        }
    }


    /**
     Create a list of font families if we don't have one.
     */
    internal func setFontFamilies() {
        
        if !self.gotFontFamilies {
            // Clear the existing list before we begin
            self.families = [FontFamily]()
            
            // Run through the font list to extract family names via tags
            // NOTE This may change
            var got = false
            for font in self.fonts {
                got = false
                for family in self.families {
                    if family.tag == font.tag {
                        got = true
                        // FROM 2.0.0 record the creator
                        if family.creator.isEmpty {
                            if let creator = font.creator {
                                family.creator = creator
                            }
                        }
                        
                        break
                    }
                }
                
                if !got {
                    let newFamily = FontFamily()
                    newFamily.tag = font.tag
                    newFamily.isNew = font.isNew
                    
                    // FROM 2.0.0
                    newFamily.isSerif = font.isSerif
                    newFamily.style = FontFamilyStyle(rawValue: font.style) ?? .unknown
                    
                    // FROM 2.0.0
                    if font.familyName.isEmpty {
                        newFamily.name = self.getPrinteableName(font.tag)
                    } else {
                        newFamily.name = font.familyName
                    }
                    
                    if let creator = font.creator {
                        newFamily.creator = creator
                    }
                    
                    if font.tag.hasSuffix("_nfm") {
                        newFamily.isNerdFont = true
                    }
                    
                    self.families.append(newFamily)
                }
            }
            
            // Sort the family list A-Z
            self.families.sort{ (family_1, family_2) -> Bool in
                return (family_1.name < family_2.name)
            }
            
            // For each family we now know about, add the member fonts
            // to its own array of font references
            for family in self.families {
                for i in 0..<self.fonts.count {
                    let font = self.fonts[i]
                    if font.tag == family.tag {
                        if family.fontIndices == nil {
                            family.fontIndices = [Int]()
                        }
                        
                        // Add the font's index in the primary font array
                        // to its family's own list of fonts
                        family.fontIndices!.append(i)
                    }
                }
            }
            
            // Mark that we're done
            self.gotFontFamilies = true
        }
    }


    /**
     Update the app's record of fonts in response to a notification
     from the system that some fonts' status has changed.

     Called by `updateFamilyStatus()`.
     */
    internal func updateFontStatus() {

        // Get the registered (installed) fonts from the CTFontManager
        if let registeredDescriptors = CTFontManagerCopyRegisteredFontDescriptors(.persistent, true) as? [CTFontDescriptor] {

            // Assume no fonts hve been installed
            for font in self.fonts {
                font.isInstalled = false
                font.updated = false
                font.isDownloaded = false
            }

            // Map regsitered fonts to our list to record which have been registered
            var setCount = 0
            for registeredDescriptor in registeredDescriptors {
                if let fontName = CTFontDescriptorCopyAttribute(registeredDescriptor, kCTFontNameAttribute) as? String {
#if DEBUG
                    print("CoreText Font Manager says '\(fontName)' is registered...")
#endif
                    for font in self.fonts {
                        // Match against PostScript name
                        if font.psname == fontName {
                            font.isInstalled = true
                            font.isDownloaded = true
                            font.updated = true
                            setCount += 1
#if DEBUG
                            print("  ...and matched for '\(font.name)'")
#endif
                            break
                        }
                    }
                }
            }
            
            // Did we just update fewer fonts than are registered?
            // If so it's probably because there's a name mismatch, ie.
            // the filename-derived name != the PostScript name
            if setCount < registeredDescriptors.count {
                // Some missing fonts, so check by URL
                for registeredDescriptor in registeredDescriptors {
                    if let fontName = CTFontDescriptorCopyAttribute(registeredDescriptor, kCTFontNameAttribute) as? String {
                        for font in self.fonts {
                            if !font.updated {
                                // Eg. 'TradeWinds' and 'TradeWinds-Regular'
                                // TODO Needs some safety checking/more efficient
                                if font.psname.contains(fontName) {
                                    font.isInstalled = true
                                    font.isDownloaded = true
                                    font.updated = true
#if DEBUG
                                    print("Font PostScript name changed from '\(font.name)' to '\(fontName)'")
#endif
                                    font.psname = fontName
                                    break
                                }
                            }
                        }
                    }
                }
            }

            // Persist the updated font list
            self.saveFontList()
        } else {
            NSLog("[ERROR] Could not list new registrations")
        }
    }


    // MARK: - Family Handling Action Functions

    /**
     Install all available font families, downloading as necessary.

     NOTE Set to `@objc` because it's called as a selector.
     */
    @objc
    internal func installAllFamilies(_ sender: Any) {

        if self.isActive {
            // Downloading one or all fonts
            if self.installAll {
                // Already running this, so bail quietly
                return
            }

            // Only a single font is being installed, so queue up a pending Install All operation
            // This is the only place this should be set (i.e., when a single font is being installed
            // and the user quickly clicks Install All)
            if !self.pendAll {
                self.pendAll = true
            }

            return
        }

        // If a family is not marked as installed, assume it is not
        // downloaded (it might be present) and attempt to get it
        let pendingFamilies = self.families.filter { !$0.fontsAreInstalled && $0.progress == nil }
        if pendingFamilies.isEmpty {
            return
        }

        // FROM 2.3.0 -- Use Swift Concurrency
        // The downloads and registrations take place in system processes, so these
        // tasks run on the main actor and simply suspend while awaiting each outcome
        self.isActive = true
        self.installAll = true
        Task {
            await withTaskGroup(of: Void.self) { group in
                for family in pendingFamilies {
                    group.addTask {
                        await self.acquireFamily(family)
                    }
                }
            }

            // All families have now been processed, whatever their outcome
            self.finishInstalls()
        }
    }


    /**
     Uninstall all available fonts.
     */
    internal func removeAllFamilies() {

        // Assemble the PostScript names of each family's fonts.
        // These will be passed to the API for deregistration.
        // FROM 2.3.0 -- This is done on the main thread as it's quick
        //               and it updates state that the UI reads
        var postScriptNames = [String]()
        for family in self.families {
            if family.fontsAreDownloaded {
                // Update the family's state information
                family.fontsAreInstalled = false
                family.fontsAreDownloaded = false

                if let fontIndices = family.fontIndices {
                    for fontIndex in fontIndices {
                        let font = self.fonts[fontIndex]
                        postScriptNames.append(font.psname)

                        // Update the font's state information
                        font.isInstalled = false
                        font.isDownloaded = false
                    }
                }
            }
        }

        if postScriptNames.isEmpty {
            return
        }

        // FROM 1.1.1
        // Add the number of fonts removed to the current total
        self.totalInstallCount += postScriptNames.count

        // FROM 2.3.0 -- Use Swift Concurrency
        self.isActive = true
        Task {
            await self.deregisterFonts(postScriptNames)
        }
    }


    /**
     Acquire a single font family resource using on-demand, and register it.

     Callers that install a single family use this. It marks the app as busy,
     and tidies up once the family has been processed.

     - Parameters:
        - family The FontFamily to retrieve.
     */
    internal func installFamily(_ family: FontFamily) {

         if self.installAll {
            showAlert("You’re already installing all typefaces", "The typeface you just selected is being installed from a previous action.")
            return
        }

        self.isActive = true

        // FROM 2.3.0 -- Use Swift Concurrency
        Task {
            await self.acquireFamily(family)
            self.finishInstalls()
        }
    }


    /**
     Remove a single font family.
     */
    internal func removeFamily(_ family: FontFamily) {

        if let fontIndices = family.fontIndices {
            // Iterate the family's fonts, clearing their flags and adding their
            // PostScript names to the array we'll use to deregister them
            var psNames = [String]()
            family.fontsAreInstalled = false
            family.fontsAreDownloaded = false

            for fontIndex in fontIndices {
                let font = self.fonts[fontIndex]
                font.isInstalled = false
                font.isDownloaded = false
                psNames.append(font.psname)
            }

            // FROM 2.3.0 -- Use Swift Concurrency
            self.isActive = true
            Task {
                await self.deregisterFonts(psNames)
            }
        }

        // FROM 1.1.1
        // Add the number of fonts removed to the current total
        self.totalInstallCount += 1
    }


    /**
     Acquire a single font family resource using on-demand, then register its fonts.

     FROM 2.3.0 -- Use Swift Concurrency. This runs on the main actor: the download and
     registration are performed by system processes, so awaiting them doesn't block the UI.

     - Parameters:
        - family The FontFamily to retrieve.
     */
    internal func acquireFamily(_ family: FontFamily) async {

        // Retain the asset request until registration is complete,
        // so the downloaded resources remain accessible
        var fontRequest: NSBundleResourceRequest? = nil

        if !family.fontsAreDownloaded {
#if DEBUG
            print("Family '\(family.name)' not downloaded")
#endif
            // The family's font resource has not been downloaded so get its asset catalog tag
            // ('family.tag') and assemble an asset request
            let tags: Set<String> = Set([family.tag])
            let request = NSBundleResourceRequest(tags: tags)
            fontRequest = request

            // Store the progress recorder and update the UI
            // so the Activity Indicator is shown
            family.progress = request.progress
            self.updateFontList()

            // Set a timeout on this family-specific request. Cancelling the
            // request's progress causes `beginAccessingResources()` to throw.
            // The task returns `true` if the timeout was triggered.
            let timeout = Task { () -> Bool in
                try? await Task.sleep(for: .seconds(FONTISMO_CONSTANTS.TIMEOUTS.FONT_DOWNLOAD))
                if Task.isCancelled {
                    return false
                }

                request.progress.cancel()
                return true
            }

            do {
                try await request.beginAccessingResources()
                timeout.cancel()
            } catch {
                // NOTE Item not downloaded if an error is thrown, eg. in Airplane Mode or on timeout
                timeout.cancel()
                let didTimeOut = await timeout.value
                NSLog("[ERROR] \(error.localizedDescription)")

                // Stop the main display activity indicator for this family
                family.progress = nil

                if didTimeOut {
                    self.showAlert("Sorry!", "Fontismo could not access the requested typeface because it could not connect to the App Store. Please check your Internet connection and try again.")
                } else {
                    self.showAlert("Sorry!", "Fontismo could not access the requested typeface because it was unable to connect to the App Store. Please check your Internet connection and try again.\n(\(error.localizedDescription))")
                }

                // FROM 1.2.0
                // Turn off the detail view controller's progress indicator
                if let dvc = self.detailViewController, !dvc.downloadView.isHidden {
                    dvc.downloadView.doHide(didTimeOut)
                }

                // Update the main font list
                self.updateFontList()
                return
            }
#if DEBUG
            print("Family '\(family.name)' downloaded")
#endif
            // Stop the main display activity indicator for this family
            // This will reflected in the main UI when `updateFontList()` is called
            family.progress = nil

            // Keep the downloaded file around permanently, i.e., until the app is deleted
            Bundle.main.setPreservationPriority(1.0, forTags: tags)

            // Update the font's state
            family.fontsAreDownloaded = true
        } else {
            // Font family should already be downloaded
#if DEBUG
            print("Family '\(family.name)' already downloaded")
#endif
        }

        // Register the font with the OS
        await self.registerFamily(family)

        // Registration is complete so we no longer need access to the resources
        fontRequest?.endAccessingResources()
    }


    /**
     Register a family's fonts.

     NOTE This causes the system's Install dialog to be displayed.

     - Parameters:
        - family The Font Family to register.
     */
    func registerFamily(_ family: FontFamily) async {

        if let fontIndices = family.fontIndices {
            // FROM 2.1.0
            // Change the retrieval view text
            self.detailViewController?.downloadView.doShow("Registering...")

            // Add the fonts' FILE NAMEs to 'fontNames'
            var fontNames = [String]()
            for fontIndex in fontIndices {
                let font = self.fonts[fontIndex]
                fontNames.append(font.name)
            }
#if DEBUG
            print("Registering family '\(family.name)'...")
#endif
            // Register the family's fonts using the API
            self.totalInstallCount += 1
            let errors = await Self.registerFonts(named: fontNames)
#if DEBUG
            print("Font registration operation complete")
#endif
            for error in errors {
                NSLog("[ERROR] \(error.localizedDescription)")

                // FROM 2.0.0
                // Check for user cancellation
                // FROM 2.3.0 -- Check the error code, not the (localized) description
                if error.domain == (kCTFontManagerErrorDomain as String) && error.code == CTFontManagerError.cancelledByUser.rawValue {
                    self.detailViewController?.doCancelInstall()
                    break
                }

                // Post a warning
                self.showAlert("Sorry!", "Fontismo had a problem registering typeface \(family.name).\n(\(error.localizedDescription)).")
            }

            // Update the fonts' status and update the UI
            self.updateFontList()
        }
    }


    /**
     Complete an install operation: mark the app as idle, refresh
     the detail view and, if appropriate, request a review.

     FROM 2.3.0 -- Replaces the 'done' handling in the old registration callback.
     */
    func finishInstalls() {

        // If we're here from an Install All update that state
        if self.installAll {
            self.installAll = false
        }

        // Mark the process as done
        self.isActive = false

        // Show the font on the detail view, if it's up
        if let dvc = self.detailViewController {
            dvc.configureView()
        }

        // If we're here after a single install quickly followed by an Instal All,
        // trigger the pending Install All operation and exit immediately
        if self.pendAll {
            self.pendAll = false
            installAllFamilies(self)
            return
        }

        // FROM 1.1.1
        // Check if we need to run a review prompt
        if self.totalInstallCount > FONTISMO_CONSTANTS.REVIEW_TRIGGER_INSTALL_COUNT {
            self.totalInstallCount = 0
            UserDefaults.standard.set(self.totalInstallCount, forKey: FONTISMO_CONSTANTS.PREFS_KEYS.FONT_INSTALL_COUNT)
            self.requestReview()
        }
    }


    /**
     Update family status properties.

     Where possible rely on the OS for state data.
     */
    internal func updateFamilyStatus() {
        
        // Update the status of all the fonts
        self.updateFontStatus()
#if DEBUG
        print("---------------------------------------------------")
#endif
        // Use the font data to set the familiies' status
        var installedCount = 0
        for (i, family) in self.families.enumerated() {
            // Familities fonts have been downloaed - have they been installed?
            // The number of font installations should match the number of
            // fonts in the family
            var installed = 0
            var downloaded = 0

            if let fontIndices = family.fontIndices {
                for fontIndex in fontIndices {
                    let font = self.fonts[fontIndex]
                    installed += (font.isInstalled ? 1 : 0)
                    downloaded += (font.isDownloaded ? 1 : 0)
                }
                
                // Families are only considered installed if all their members are
                family.fontsAreInstalled = installed == fontIndices.count
                family.fontsAreDownloaded = downloaded == fontIndices.count

                installedCount += (family.fontsAreInstalled ? 1 : 0)
#if DEBUG
                let count = String(format:"%03d", i + 1)
                print("\(family.isNew ? "NEW" : "   ") \(count). Family '\(family.name)': downloads: \(downloaded), installs: \(installed) of \(fontIndices.count). Style: \(family.style), serif: \(family.isSerif ? "YES" : "NO")")
#endif
                // Turn off progress if it's still active
                if fontIndices.count == installed {
                    if family.progress != nil {
                        family.progress = nil
                    }
                }
            }
        }

        // Set the font installed/not installed count
        let fontString = installedCount == 1 ? "typeface" : "typefaces"
        let headString = installedCount == 0 ? "No" : "\(installedCount)"
        self.titleView.infoLabel.text = "\(headString) \(fontString) of \(self.families.count) installed, \(self.displayFamilies.count) shown"
    }


    // MARK: - Font Handling Callback Functions

    /**
     The app has received a font status update notification
     eg. the user removed a font using the system UI.

     NOTE Set to `@objc` because it's called as a selector.
     */
    @objc
    internal func fontStatesChanged(_ note: NSNotification) {

        // Update the families' status the UI
        // FROM 2.1.0 but only when we didn't initiate the change
        Task {
            @MainActor in
                if !self.isActive {
                    self.updateFontList()
                    if let dvc = self.detailViewController {
                        dvc.configureView()
                    }
            }
        }
    }


    // MARK: - Font Registration Functions

    /**
     Register fonts by asset name.

     FROM 2.3.0 -- Wraps `CTFontManagerRegisterFontsWithAssetNames()`, whose handler is called
     on a system queue, possibly multiple times. It returns once the system signals completion.
     This is `nonisolated` so the handler is not assumed to run on the main actor; it only
     touches local state.

     - Parameters:
        - names The fonts' asset (file) names.

     - Returns Any errors reported by the system. An empty array indicates success.
     */
    nonisolated private static func registerFonts(named names: [String]) async -> [NSError] {

        await withCheckedContinuation { continuation in
            var errors = [NSError]()
            CTFontManagerRegisterFontsWithAssetNames(names as CFArray, nil, .persistent, true) { (cfErrors, done) in
                errors += (cfErrors as NSArray).compactMap { $0 as? NSError }
                if done {
                    continuation.resume(returning: errors)
                }

                // Always continue, so that the final 'done' call is guaranteed to arrive
                return true
            }
        }
    }


    /**
     Deregister the specified fonts, then update the UI.

     FROM 2.3.0 -- Use Swift Concurrency.

     - Parameters:
        - postScriptNames The PostScript names of the fonts to remove.
     */
    internal func deregisterFonts(_ postScriptNames: [String]) async {

        let errors = await Self.unregisterFonts(named: postScriptNames)
        for error in errors {
            // For now, just log the error
            NSLog("[ERROR] \(error.localizedDescription)")
        }
#if DEBUG
        print("Font deregistration operation complete")
#endif
        // Update the fonts' status to match the system,
        // save, and update the UI
        self.isActive = false
        self.updateFontList()
        if let dvc = self.detailViewController {
            dvc.configureView()
        }
    }


    /**
     Deregister fonts by PostScript name.

     FROM 2.3.0 -- Wraps `CTFontManagerUnregisterFontDescriptors()`, as `registerFonts(named:)`.

     - Parameters:
        - psNames The fonts' PostScript names.

     - Returns Any errors reported by the system. An empty array indicates success.
     */
    nonisolated private static func unregisterFonts(named psNames: [String]) async -> [NSError] {

        // Font Descriptors take POSTSCRIPT NAMES
        let fontDescs = psNames.map { UIFontDescriptor(name: $0, size: 48.0) }

        return await withCheckedContinuation { continuation in
            var errors = [NSError]()
            CTFontManagerUnregisterFontDescriptors(fontDescs as CFArray, .persistent) { (cfErrors, done) in
                errors += (cfErrors as NSArray).compactMap { $0 as? NSError }
                if done {
                    continuation.resume(returning: errors)
                }

                // Always continue, so that the final 'done' call is guaranteed to arrive
                return true
            }
        }
    }


    // MARK: - Utility Functions

    /**
     Simple font name sorting routine.
     */
    internal func sortFonts() {

        self.fonts.sort { (font_1, font_2) -> Bool in
            return (font_1.name < font_2.name)
        }
    }


    /**
     Using an index in the main fonts collection, identify
     the indexed font's family and return it.

     - Parameters:
        - index The index of one of the family's fonts.

     - Returns The indexed font's Font Family.
     */
    internal func familyFromFontIndex(_ index: Int) -> FontFamily {
        
        for family in self.families {
            if let fontIndices = family.fontIndices {
                for fontIndex in fontIndices {
                    if fontIndex == index {
                        return family
                    }
                }
            }
        }
        
        // ERROR
        return self.families[0]
    }


    /**
     Report if any number of fonts have been installed.

     - Returns `true` if at least one font has been installed, otherwise `false`.
     */
    internal func anyFontsInstalled() -> Bool {
        
        var installedCount = 0
        
        for family in self.families {
            installedCount += (family.fontsAreInstalled ? 1 : 0)
        }
        
        return (installedCount != 0)
    }


    /**
     Report if all the available fonts have been installed.

     - Returns `true` if all fonts have been installed, otherwise `false`.
     */
    internal func allFontsInstalled() -> Bool {
        
        var installedCount = 0
        
        for family in self.families {
            installedCount += (family.fontsAreInstalled ? 1 : 0)
        }
        
        return (installedCount == self.families.count)
    }


    /**
     Get the family human-readable name from the tag,
     eg. convert `my_font_one` to `My Font One`.

     - Parameters:
        - name      The font's PostScript name.
        - separator The separator symbol used in the name. Default: `_`.

     - Returns The human-readable font name.
     */
    internal func getPrinteableName(_ name: String, _ separator: String = "_") -> String {
        
        // FROM 1.2.0
        // Hack for Amatic Sc -> Amatic Small Caps
        if name == "amatic_sc" {
            return "Amatic Small Caps"
        }
        
        var printeableName = ""
        let parts = name.components(separatedBy: separator)

        if parts.count > 1 {
            for part in parts {
                if part != "nfm" {
                    printeableName += part.capitalized + " "
                }
            }

            // Remove the final ' ', always present
            printeableName = String(printeableName.dropLast())
        } else {
            printeableName = parts[0].capitalized
        }
        
        return printeableName
    }
}
