/*
 *  TipViewController.swift
 *  Fontismo
 *
 *  Created by Tony Smith on 03/04/2022.
 *  Copyright © 2026 Tony Smith. All rights reserved.
 */

import UIKit
import StoreKit


class TipViewController: UIViewController,
                         UICollectionViewDelegate,
                         UICollectionViewDataSource,
                         UICollectionViewDelegateFlowLayout {
    
    // MARK: - UI Outlets

    @IBOutlet weak var storeProgress: UIActivityIndicatorView!
    @IBOutlet weak var priceCollectionView: UICollectionView!
    @IBOutlet weak var upperLogoConstraint: NSLayoutConstraint!
    @IBOutlet weak var upperTextConstraint: NSLayoutConstraint!
    // FROM 2.2.0
    @IBOutlet weak var exitButtonTopConstraint: NSLayoutConstraint!
    @IBOutlet weak var exitButtonRightConstraint: NSLayoutConstraint!


    // MARK: Private Properties
    
    private var storeController: StoreController? = nil
    private var clickedCell: TipViewCollectionViewCell? = nil
    private var deferred: String? = nil
    private var deferTime: Date = Date(timeIntervalSinceNow: 0.0)
    private var productIcons: [String] = ["🍬", "☕️", "🍩", "🥧", "🍱"]


    // MARK: - Lifecycle Functions

    override func viewDidLoad() {
        
        super.viewDidLoad()

        // Set up the App Store mediatator
        self.storeController = StoreController()
        if self.storeController != nil {
            self.storeController!.initPaymentQueue()
        }
        
        // Set up the window and the `Done` button
        self.title = "Make a Donation"
        let doneButton = UIBarButtonItem(title: "Done",
                                         style: .done,
                                         target: self,
                                         action: #selector(self.doDone))
        navigationItem.rightBarButtonItem = doneButton
        
        // Wire it all up
        self.priceCollectionView.delegate = self
        self.priceCollectionView.dataSource = self
        
        // Prep the store-related notifications
        let nc = NotificationCenter.default
        nc.addObserver(self,
                       selector: #selector(productListReceived),
                       name: NSNotification.Name(rawValue: FONTISMO_CONSTANTS.PAYMENT_NOTIFICATIONS.UPDATED),
                       object: nil)

        nc.addObserver(self,
                       selector: #selector(showThankYou),
                       name: NSNotification.Name(rawValue: FONTISMO_CONSTANTS.PAYMENT_NOTIFICATIONS.TIP),
                       object: nil)
        
        nc.addObserver(self,
                       selector: #selector(storeFailure),
                       name: NSNotification.Name(rawValue: FONTISMO_CONSTANTS.PAYMENT_NOTIFICATIONS.FAILED),
                       object: nil)
        
        nc.addObserver(self,
                       selector: #selector(showThankYou),
                       name: NSNotification.Name(rawValue: FONTISMO_CONSTANTS.PAYMENT_NOTIFICATIONS.RESTORED),
                       object: nil)
        
        nc.addObserver(self,
                       selector: #selector(storeCancel),
                       name: NSNotification.Name(rawValue: FONTISMO_CONSTANTS.PAYMENT_NOTIFICATIONS.CANCELLED),
                       object: nil)

        nc.addObserver(self,
                       selector: #selector(purchaseDeferred),
                       name: NSNotification.Name(rawValue: FONTISMO_CONSTANTS.PAYMENT_NOTIFICATIONS.INFLIGHT),
                       object: nil)

        // FROM 2.2.0
        // Adjust the items at the top of the view under iOS 26+
        if #available(iOS 26, *) {
            self.exitButtonTopConstraint.constant = 20
            self.exitButtonRightConstraint.constant = 0
        }
    }


    override func viewWillAppear(_ animated: Bool) {
        
        // Prepare for a new appearance
        self.priceCollectionView.isHidden = true
        
        // Adjust the logo and text height constraints
        setKeyConstraints(self.view.frame.size)
        
        // Check payments can be made, etc.
        // NOTE Here in case ability is lost between appearances
        initStore()
        
        // Handle super class stuff
        super.viewWillAppear(animated)
    }


    /**
     Check that the store controller can contact the backend.
     */
    private func initStore() {
        
        // Start the loading animation
        self.storeProgress.startAnimating()
        
        // Check for the ability to purchase
        guard self.storeController!.canMakePayments else {
            self.storeProgress.stopAnimating()
            self.showWarning("Fontismo can’t access the Apple payment system right now. Please try again later.")
            return
        }
        
        // Get available products
        self.storeController!.validateProductIdentifiers()
    }


    /**
     Update the collection view on rotation.
     */
    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {

        super.viewWillTransition(to: size, with: coordinator)
        
        // Adjust the logo and text height constraints
        setKeyConstraints(size)
        
        // Update the Product list sizing
        coordinator.animate { [weak self] _  in
            self?.updateCollectionViewSize()
            self?.priceCollectionView.layoutIfNeeded()
            self?.priceCollectionView.collectionViewLayout.invalidateLayout()
        }
    }


    /**
     Set key constraints based on the screen orientation.
     
     NOTE When called ahead of a rotation, the value of `size`
          is what the frame will **become** -- otherwise it's what
          the frame **is**.

     - Parameters:
        - size The size of the constraint.
     */
    private func setKeyConstraints(_ size: CGSize) {

        if #unavailable(iOS 26) {
            let isPortrait = size.height > size.width
            if !isPortrait {
                upperLogoConstraint.constant = FONTISMO_CONSTANTS.TIP_LOGO_LANDSCAPE_SEPARATION
                upperTextConstraint.constant = FONTISMO_CONSTANTS.TIP_TEXT_LANDSCAPE_SEPARATION
            } else {
                upperLogoConstraint.constant = FONTISMO_CONSTANTS.TIP_ITEM_SEPARATION
                upperTextConstraint.constant = FONTISMO_CONSTANTS.TIP_ITEM_SEPARATION
            }
        }
    }


    /**
     Hide the Products collection view.
     */
    private func hideProductList() {

        self.priceCollectionView.isUserInteractionEnabled = false
        self.priceCollectionView.alpha = 0.5
    }


    /**
     Reload and preseent the Products collection view.
     */
    private func showProductList() {
        
        self.priceCollectionView.reloadData()
        updateCollectionViewSize()
        
        if self.deferred == nil || (Date(timeIntervalSinceNow: 0.0) > Date(timeInterval: 86400, since: self.deferTime)) {
            // Always clear the deferred flag if it's clear anyway, or the defer period is up (24 hours)
            self.deferred = nil
            self.priceCollectionView.isUserInteractionEnabled = true
            self.priceCollectionView.alpha = 1.0
        } else {
            // Still awaiting a deferred purchase so hide the Products
            hideProductList()
        }
        
        self.priceCollectionView.isHidden = false
    }


    // MARK: - Action Functions
    
    /**
     User has clicked `Done`, so just close the sheet.
     */
    @IBAction
    @objc
    func doDone(_ sender: Any) {

        self.dismiss(animated: true, completion: nil)
    }


    /**
     Async notification received when we get a list of products from the store: Show the Products.
     */
    @objc
    func productListReceived(_ note: Notification) {

        Task {
            @MainActor in
                self.onAsyncReturn()

                if let sc = self.storeController {
                    if !sc.availableProducts.isEmpty {
                        self.showProductList()
                        return
                    }
                }

                // Fall through to error: hide the Product list
                // and show a warning
                self.hideProductList()
                self.showWarning("Fontismo can’t retrieve tip options right now. Please try again later.")
        }
    }


    /**
     Async notification received if something went wrong with the purchase:
     Clear the selection and post the warnning text.
     */
    @objc
    func storeFailure(_ note: Notification) {

        Task {
            @MainActor in
                self.onAsyncReturn()
                self.processDeferred(note)
                self.hideProductList()
                self.showWarning("You weren’t able to give a tip at this time. Please try to donate again later.")
        }
    }


    /**
     Async notification received if the user cancelled the purchase:
     Just clear the selection.
     */
    @objc
    func storeCancel(_ note: Notification) {

        Task {
            @MainActor in
                self.onAsyncReturn()
                self.processDeferred(note)
        }
    }


    /**
     Async notification received if payment has been deferred --
     usually when a minor requests payment auth from a parent.
     */
    @objc
    func purchaseDeferred(_ note: Notification) {

        // FROM 2.3.0 -- Use Swift Concurrency
        // NOTE Store notifications may be posted off the main thread, so
        //      update state as well as the UI on the main actor
        Task {
            @MainActor in
                // Record the payment ID...
                if let userInfo: [AnyHashable: Any] = note.userInfo {
                    self.deferred = userInfo["pid"] as? String
                    self.deferTime = Date(timeIntervalSinceNow: 0.0)
                }

                // ...and then deactivate the Product List
                self.clearCellHighlight()
                self.hideProductList()
                self.showAlert("Thank You!", "Fontismo will wait for the payment to be authorised.")
        }
    }


    /**
     Async notification received if the user successfully made a purchase:
     // Clear the selection, hide the products, and post the thanks text.
     */
    @objc
    func showThankYou(_ note: Notification) {

        Task {
            @MainActor in
                self.processDeferred(note)
                self.onAsyncReturn()
                self.hideProductList()
                self.showThanks()
        }
    }


    /**
     Check if we have a deferred purchase (`self.deferred` != nil)
     Look for a matching product ID and clear the deferred flag if they match.
     */
    private func processDeferred(_ note: Notification) {
        
        if let pid = self.deferred {
            if let userInfo: [AnyHashable: Any] = note.userInfo {
                if pid == userInfo["pid"] as! String {
                    self.deferred = nil
                    self.deferTime = Date(timeIntervalSinceNow: 0.0)
                }
            }
        }
    }


    /**
     Generic operations to be perfomed on async return from store operations.
     */
    private func onAsyncReturn() {

        self.storeProgress.stopAnimating()
        self.clearCellHighlight()
    }


    /**
     If there's a reference to a cell, set when it's selected,
     // then clear the highlight and the stored reference.
     */
    func clearCellHighlight() {

        if let tvcv = self.clickedCell {
            tvcv.isClicked = false
            tvcv.setNeedsDisplay()
            self.clickedCell = nil
        }
    }


    // MARK: - NSCollectionViewDelegate Functions

    /**
     Return 1.
     */
    func numberOfSections(in collectionView: UICollectionView) -> Int {

        return 1
    }


    /**
     Just return the number of products we have, or zero.
     */
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {

        return self.storeController != nil ? self.storeController!.availableProducts.count : 0
    }


    /**
     Create (or retrieve) a CollectionViewItem instance and configure it.
     */
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {

        // Dequeue a generic UICollectionViewCell...
        let item = collectionView.dequeueReusableCell(withReuseIdentifier: "com.bps.tip.view.cvi", for: indexPath)
        
        // ...and make sure we actually have a TipViewCollectionViewCell
        guard let tcvc = item as? TipViewCollectionViewCell else {
            return item
        }

        let index = indexPath.row
        if index < self.productIcons.count && self.storeController != nil {
            let product = self.storeController!.availableProducts[index]
            tcvc.iconLabel.text = self.productIcons[index]
            tcvc.priceLabel.text = "\(product.localPrice ?? "0.00")"
            tcvc.product = product
            return tcvc
        }
                
        // Make the item generic on error
        tcvc.iconLabel.text = "?"
        tcvc.priceLabel.text = "0.00"
        return tcvc
    }


    /**
     A Product has been tapped, so highlight its cell and save a reference.
     */
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {

        if self.clickedCell == nil {
            let tcvc = collectionView.cellForItem(at: indexPath) as! TipViewCollectionViewCell
            if let product = tcvc.product {
                if self.storeController != nil && self.storeController!.paymentQueue != nil {
                    // Fire off the payment request
                    let payment = SKMutablePayment(product: product)
                    payment.quantity = 1
                    self.storeController!.paymentQueue!.add(payment)

                    // Mark the cell as selected
                    tcvc.isClicked = true
                    tcvc.setNeedsDisplay()
                    self.clickedCell = tcvc

                    // NOTE Outcomes handled asynchronously from this point
                    return
                }
            }

            // Fall through to error: hide the Products and show the warning
            self.hideProductList()
            self.showWarning("Fontismo can’t find the options. Please go back to the font list and try again.")
        }
    }


    func updateCollectionViewSize() {

        if let sc = self.storeController {
            if let flowLayout = priceCollectionView.collectionViewLayout as? UICollectionViewFlowLayout {
                flowLayout.itemSize = CGSize(width: self.priceCollectionView.frame.size.width / CGFloat(sc.availableProducts.count + 1), height: self.priceCollectionView.frame.size.height)
                flowLayout.minimumLineSpacing = 0.0
                flowLayout.minimumInteritemSpacing = 0.2
            }
        }
    }


    /**
     Pop up a general warning alert.
     */
    private func showWarning(_ note: String? = nil) {
        
        var message = "You can’t give a tip at this time. Please try again later."
        if note != nil {
            message = note!
        }
        
        self.showAlert("Sorry!", message)
    }


    /**
     Pop up a `thanks for your purchase` alert.
     */
    private func showThanks() {
        
        self.showAlert("Thank You!", "Your donation is very gratefully received and will assist further Fontismo development.", true)
    }


    /**
     Generic alert display function which ensures the alert is actioned on the main thread.

     - Parameters:
        - title   The alert's heading.
        - message The alert's body text.
        - doExit  `true` to exit immediately. Default: `false`.
     */
    private func showAlert(_ title: String, _ message: String, _ doExit: Bool = false) {

        Task {
            @MainActor in
                let alert = UIAlertController(title: title,
                                              message: message,
                                              preferredStyle: .alert)

                // Set the exit closure: it just closes the view controller
                let outHandler: ((UIAlertAction) -> Void) = { action in
                    self.doDone(self)
                }

                alert.addAction(UIAlertAction(title: NSLocalizedString("OK", comment: "Default action"),
                                              style: .default,
                                              handler: (!doExit ? nil : outHandler)))
            
                // In case this is called while the view
                // has no preseting parent
                if self.view.superview != nil {
                    self.present(alert,
                                 animated: true,
                                 completion: nil)
                }
        }
    }
}
