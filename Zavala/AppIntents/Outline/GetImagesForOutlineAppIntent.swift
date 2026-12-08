//
//  GetImagesForOutline.swift
//  Zavala
//
//  Created by Maurice Parker on 7/6/24.
//

import Foundation
import AppIntents

struct GetImagesForOutlineAppIntent: AppIntent, CustomIntentMigratedAppIntent, PredictableIntent, ZavalaAppIntent {
    static let intentClassName = "GetImagesForOutlineIntent"
    static let title: LocalizedStringResource = LocalizedStringResource("intent.title.get-images-for-outline", comment: "Intent title: Get Images for Outline")
    static let description = IntentDescription(LocalizedStringResource("intent.descrption.get-images-for-outline", comment: "Gets all the Images associated with the given Outline. Useful for integrating with Outlines exported as Markdown."))

    @Parameter(title: LocalizedStringResource("intent.parameter.outline", comment: "Intent parameter: Outline"))
	var outline: OutlineAppEntity

    static var parameterSummary: some ParameterSummary {
        Summary("intent.summary.get-images-for-\(\.$outline)")
    }

    static var predictionConfiguration: some IntentPredictionConfiguration {
        IntentPrediction(parameters: (\.$outline)) { outline in
            DisplayRepresentation(
				title: LocalizedStringResource("intent.prediction.get-images-for-\(outline)", comment: "Intent Prediction: Get Images for <Outline>"),
				subtitle: nil
            )
        }
    }

	@MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<[IntentFile]> {
		resume()

		guard let outline = findOutline(outline) else {
			await suspend()
			throw ZavalaAppIntentError.outlineNotFound
		}

		guard !(outline.isLocked ?? false) else {
			await suspend()
			throw ZavalaAppIntentError.outlineIsLocked
		}

		var files = [IntentFile]()
		
		outline.load()
		
		guard let imageGroups = outline.images?.values, !imageGroups.isEmpty else {
			await outline.unload()
			await suspend()
			return .result(value: files)
		}

		let allImages = imageGroups.flatMap({ $0 })

		// Return file backed IntentFiles instead of in-memory data. In-memory data gets serialized
		// into the reply sent back to Shortcuts, which fails with an "Unknown Error" when the
		// outline has many or large images.
		let dirURL = URL.temporaryDirectory.appending(path: "GetImagesForOutline").appending(path: UUID().uuidString)

		do {
			try FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)

			for image in allImages {
				guard let data = image.data else { continue }
				let filename = "\(image.id.imageUUID).png"
				let imageURL = dirURL.appending(path: filename)
				try data.write(to: imageURL)

				var file = IntentFile(fileURL: imageURL, filename: filename, type: .png)
				file.removedOnCompletion = true
				files.append(file)
			}
		} catch {
			await outline.unload()
			await suspend()
			throw error
		}

		await outline.unload()

		await suspend()
		return .result(value: files)
    }
	
}


