import CoreVideo
import Foundation
import WebRTC

final class LumaPlane {
  let ptr: UnsafePointer<UInt8>
  let width: Int
  let height: Int
  let stride: Int
  private let pixelBuffer: CVPixelBuffer?
  private let i420: RTCI420BufferProtocol?

  init?(pixelBuffer: CVPixelBuffer) {
    CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
    let base = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0)
    stride = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0)
    width = CVPixelBufferGetWidthOfPlane(pixelBuffer, 0)
    height = CVPixelBufferGetHeightOfPlane(pixelBuffer, 0)
    guard let base else {
      CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly)
      return nil
    }
    ptr = UnsafePointer(base.assumingMemoryBound(to: UInt8.self))
    self.pixelBuffer = pixelBuffer
    i420 = nil
  }

  init(i420: RTCI420BufferProtocol) {
    ptr = UnsafePointer(i420.dataY)
    width = Int(i420.width)
    height = Int(i420.height)
    stride = Int(i420.strideY)
    pixelBuffer = nil
    self.i420 = i420
  }

  func unlock() {
    if let pixelBuffer {
      CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly)
    }
  }
}
