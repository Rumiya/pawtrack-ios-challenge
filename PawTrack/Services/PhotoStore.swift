//
//  PhotoStore.swift
//  PawTrack
//
//  Created by Rumiya Murtazina on 4/19/26.
//

import UIKit

enum PhotoStoreError: Error {
    case jpegEncodingFailed
}

final class PhotoStore {
    static let shared = PhotoStore()

    private let fileManager: FileManager

    private init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    func save(_ image: UIImage, for visitID: Visit.ID) throws -> String {
        guard let data = image.jpegData(compressionQuality: 0.85) else {
            throw PhotoStoreError.jpegEncodingFailed
        }

        let filename = "\(visitID)-\(UUID().uuidString).jpg"
        let url = try photoDirectoryURL().appendingPathComponent(filename)
        try data.write(to: url, options: [.atomic])
        return filename
    }

    func image(named filename: String) -> UIImage? {
        guard let url = try? photoDirectoryURL().appendingPathComponent(filename) else {
            return nil
        }

        return UIImage(contentsOfFile: url.path)
    }

    private func photoDirectoryURL() throws -> URL {
        let documentsURL = try fileManager.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directoryURL = documentsURL.appendingPathComponent("VisitPhotos", isDirectory: true)

        if !fileManager.fileExists(atPath: directoryURL.path) {
            try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        }

        return directoryURL
    }
}
