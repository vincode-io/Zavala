//
//  EditorTagViewCell.swift
//  Zavala
//
//  Created by Maurice Parker on 1/29/21.
//

import UIKit

@MainActor
protocol EditorTagViewCellDelegate: AnyObject {
	func editorTagDeleteTag(name: String)
}

class EditorTagViewCell: UICollectionViewCell {
    
	var name: String? {
		didSet {
			setNeedsUpdateConfiguration()
		}
	}
	
	weak var delegate: EditorTagViewCellDelegate? {
		didSet {
			setNeedsUpdateConfiguration()
		}
	}
	
	override func updateConfiguration(using state: UICellConfigurationState) {
		super.updateConfiguration(using: state)
		var content = EditorTagContentConfiguration(name: name).updated(for: state)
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
	
}
