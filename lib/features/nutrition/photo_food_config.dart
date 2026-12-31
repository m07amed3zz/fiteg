/// Where the photo analyser lives.
///
/// The Worker holds the Gemini key; the app never does. Set this to the deployed
/// Worker URL (for example `https://fiteg-photo.<account>.workers.dev`) and the
/// camera path starts working with no other change. While it is empty the app
/// says the feature is not set up yet and sends the user to manual search.
class PhotoFoodConfig {
  static const String workerUrl = 'https://fiteg-photo.akhbar-eg.workers.dev';
  static bool get isConfigured => workerUrl.isNotEmpty;
}
