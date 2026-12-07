/*
 *  RetrievalView.swift
 *  Fontismo
 *
 *  Created by Tony Smith on 30/10/2024.
 *  Copyright © 2026 Tony Smith. All rights reserved.
 */

import UIKit


final class RetrievalView: UIView {

    // Translucent view containing font family download progress updates.
    // Displayed only on the Detail View Controller


    // MARK: - Outlet Properties
    
    @IBOutlet weak var downloadProgress: UIActivityIndicatorView!
    @IBOutlet weak var backgroundView: UIVisualEffectView!
    // FROM 2.1.0
    @IBOutlet weak var actionLabel: UILabel!


    // MARK: - Private Properties

    private var backgroundSetFor26: Bool = false


    // MARK: - Control Functions

    /**
     Present the view and start animating the indicator.
     */
    func doShow(_ text: String = "Retrieving...") {

        // FROM 2.2.0
        // Make the background glass for 26
        if #available(iOS 26, *), !self.backgroundSetFor26 {
            self.backgroundView.effect = UIGlassEffect(style: .clear)
            self.backgroundSetFor26 = true
        }

        self.downloadProgress.startAnimating()
        self.actionLabel.text = text
        self.isHidden = false
    }


    /**
     Stop the indicator and hide the view.
     */
    func doHide(_ now: Bool = false) {

        if !now {
            // FROM 2.3.0 -- Use Swift Concurrency
            // Views are main actor-isolated, so this task resumes on the main thread
            Task {
                try? await Task.sleep(for: .seconds(1.2))
                self.downloadProgress.stopAnimating()
                self.isHidden = true
            }
        } else {
            self.downloadProgress.stopAnimating()
            self.isHidden = true
        }
    }
}
