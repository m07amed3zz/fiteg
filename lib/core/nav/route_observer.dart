import 'package:material_ui/material_ui.dart';

/// Lets widgets that own a video or timer stop while another route covers them.
final RouteObserver<ModalRoute<void>> appRouteObserver = RouteObserver<ModalRoute<void>>();
