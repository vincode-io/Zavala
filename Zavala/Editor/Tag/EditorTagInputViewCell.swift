//
//  EditorTagInputViewCell.swift
//  Zavala
//
//  Created by Maurice Parker on 1/29/21.
//

import UIKit
import VinOutlineKit

@MainActor
protocol EditorTagInputViewCellDelegate: AnyObject {
	var editorTagInputUndoManager: UndoManager? { get }
	var editorTagInputTags: [Tag]? { get }
	func editorTagInputLayoutEditor()
	func editorTagInputTextFieldDidBecomeActive(_: EditorTagInputTextField)
	func editorTagInputTextFieldDidBecomeInactive()
	func editorTagInputTextFieldDidReturn()
	func editorTagInputTextFieldCreateTag(name: String)
}

class EditorTagInputViewCell: UICollectionViewCell {
	
	var outlineID: EntityID? {
		didSet {
			setNeedsUpdateConfiguration()
		}
	}

	weak var delegate: EditorTagInputViewCellDelegate? {
		didSet {
			setNeedsUpdateConfiguration()
		}
	}

	override func updateConfiguration(using state: UICellConfigurationState) {
		super.updateConfiguration(using: state)

		guard let outlineID else { return }
		var content = EditorTagInputContentConfiguration(outlineID: outlineID).updated(for: state)
		content.delegate = delegate
		contentConfiguration = content
	}

	// The tags section is a horizontal group that throws if a single item is wider than
	// the group, so keep large Dynamic Type sizes and rotations from overflowing it.
	override func preferredLayoutAttributesFitting(_ layoutAttributes: UICollectionViewLayoutAttributes) -> UICollectionViewLayoutAttributes {
		let attributes = super.preferredLayoutAttributesFitting(layoutAttributes)
		if let collectionView = superview as? UICollectionView {
			attributes.size.width = min(attributes.size.width, collectionView.safeAreaLayoutGuide.layoutFrame.width)
		}
		return attributes
	}

	func takeCursor() {
		guard let textField = (contentView as? EditorTagInputContentView)?.inputPill.textField else { return }
		textField.becomeFirstResponder()
	}
	
}
