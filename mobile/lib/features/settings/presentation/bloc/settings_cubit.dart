import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/app_settings.dart';

class SettingsCubit extends Cubit<AppSettings> {
  SettingsCubit() : super(AppSettings.defaults());
}
