/*
 *  IntroViewController.swift
 *  Fontismo
 *
 *  Created by Tony Smith on 10/04/2020.
 *  Copyright © 2026 Tony Smith. All rights reserved.
 */

import UIKit


final class IntroViewController: UIViewController {

    // A sub-class of UIViewController used to add a close button
    // to the presented view


    // MARK: - UI Outlet Properties
    
    @IBOutlet weak var ownTextView: UITextView!


    // MARK: - Lifecycle Functions
    
    override func viewDidLoad() {
        
        super.viewDidLoad()
        
        // FROM 2.0.0
        // Process the text we'll display
        self.makeDisplayString()
    }


    // MARK: - Action Functions
    
    /**
     Close the Help panel
     */
    @IBAction
    func doClose(_ sender: Any) {

        self.dismiss(animated: true, completion: nil)
    }


    // MARK: - Utility Functions

    /**
     Add images to the intro text string
     
     NOTE The string uses `#` as an image placeholder
     
     FROM 2.0.0
     */
    internal func makeDisplayString() {
        
        var mas = NSMutableAttributedString(attributedString: self.ownTextView.attributedText)
        if let image = UIImage(systemName: "square.and.arrow.down") {
            mas = addImage(mas, 0, image.withTintColor(.label))
        }
        
        if let image = UIImage(systemName: "trash") {
            mas = addImage(mas, 1, image.withTintColor(.label))
        }
        
        if let image = UIImage(systemName: "ellipsis.circle") {
            mas = addImage(mas, 2, image.withTintColor(.label))
        }
        
        let range = NSRange(location: 0, length: mas.length)
        mas.addAttribute(NSAttributedString.Key.foregroundColor,
                         value: UIColor.label,
                         range: range)
        
        // Apply the processed text
        self.ownTextView.attributedText = mas
    }


    /**
     Insert the supplied image into the text, replacing the placeholder `#`
     
     FROM 2.0.0
     */
    internal func addImage(_ text: NSMutableAttributedString, _ imageIndex: Int, _ image: UIImage) -> NSMutableAttributedString {
        
        // Each call replaces a placeholder, so the next one to fill is always the first
        // remaining `#`. If there isn't one, just return the source text
        guard let index = text.string.firstIndex(of: "#") else { return text }

        // Remove the placeholder and replace it with an image insertion (the image is the one supplied)
        let imageAttachment = NSTextAttachment()
        imageAttachment.image = image
        let result = NSMutableAttributedString(attributedString: text)
        result.replaceCharacters(in: NSRange(index...index, in: text.string),
                                 with: NSAttributedString(attachment: imageAttachment))
        return result
    }
}
