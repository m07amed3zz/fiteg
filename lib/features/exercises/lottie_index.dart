/// Exercises whose detail screen shows a vector Lottie animation
/// (flatreps/exercise-animations, CC BY 4.0).
const Set<String> lottieSlugs = {
  'cat_cow',
  'deadlift',
  'wg_burpee',
  'wg_childs_pose',
  'wg_forward_lunge',
  'wg_jumping_jack',
  'wg_running',
};

String? lottieAssetFor(String slug) =>
    lottieSlugs.contains(slug) ? 'assets/lottie/$slug.json' : null;
