/// Freezes every continuous animation so screenshots can be captured at a
/// fixed frame. Only tests set this; the app never does.
class MotionFlag {
  MotionFlag._();
  static bool freeze = false;
}
