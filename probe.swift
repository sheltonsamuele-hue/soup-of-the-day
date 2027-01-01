import Foundation
for u in CommandLine.arguments.dropFirst() {
  let g = DispatchSemaphore(value: 0)
  URLSession(configuration: .ephemeral).dataTask(with: URL(string: u)!) { d, _, e in
    if let e = e as NSError? { print("SWIFT", u, "ERR", e.code, e.localizedDescription, (e.userInfo["_kCFStreamErrorCodeKey"] ?? "")) }
    else { print("SWIFT", u, "OK", String(decoding: d!, as: UTF8.self).prefix(60)) }
    g.signal()
  }.resume()
  g.wait()
}
