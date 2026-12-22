import 'package:flutter/widgets.dart' show IconData;

const _package = 'denial_material_you';
const _outlined = 'MaterialSymbolsRounded';
const _solid = 'MaterialSymbolsRoundedFilled';

/// Material Symbols Rounded, the icons of Android 16, by their own names.
///
/// Android draws an icon outlined, and filled where it stands for something
/// that is on or selected. Written by tools/symbols/swap_icons.py of Denial
/// Material You; a symbol that isn't in the fonts has to be added there.
abstract final class Symbols {
  /// [icon] as Android draws it for something that is [on] or off. Only turns
  /// the symbols here: an icon of another plugin stays what it is.
  static IconData when(IconData icon, {required bool on}) =>
      on && icon.fontFamily == _outlined && icon.fontPackage == _package
      ? _filled[icon.codePoint] ?? icon
      : icon;

  // One symbol a line.
  // dart format off
  static const acUnit = IconData(0xeb3b, fontFamily: _outlined, fontPackage: _package);
  static const add = IconData(0xe145, fontFamily: _outlined, fontPackage: _package);
  static const addBox = IconData(0xe146, fontFamily: _outlined, fontPackage: _package);
  static const addBoxFilled = IconData(0xe146, fontFamily: _solid, fontPackage: _package);
  static const addToHomeScreen = IconData(0xe1fe, fontFamily: _outlined, fontPackage: _package);
  static const addToHomeScreenFilled = IconData(0xe1fe, fontFamily: _solid, fontPackage: _package);
  static const airplanemodeActive = IconData(0xe195, fontFamily: _outlined, fontPackage: _package);
  static const alignHorizontalLeft = IconData(0xe00d, fontFamily: _outlined, fontPackage: _package);
  static const alignHorizontalRight = IconData(0xe010, fontFamily: _outlined, fontPackage: _package);
  static const alternateEmail = IconData(0xe0e6, fontFamily: _outlined, fontPackage: _package);
  static const apps = IconData(0xe5c3, fontFamily: _outlined, fontPackage: _package);
  static const arrowBack = IconData(0xe5c4, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const arrowDownward = IconData(0xe5db, fontFamily: _outlined, fontPackage: _package);
  static const arrowDropDown = IconData(0xe5c5, fontFamily: _outlined, fontPackage: _package);
  static const arrowForward = IconData(0xe5c8, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const arrowOutward = IconData(0xf8ce, fontFamily: _outlined, fontPackage: _package);
  static const article = IconData(0xef42, fontFamily: _outlined, fontPackage: _package);
  static const articleFilled = IconData(0xef42, fontFamily: _solid, fontPackage: _package);
  static const attachFile = IconData(0xe226, fontFamily: _outlined, fontPackage: _package);
  static const autoAwesome = IconData(0xe65f, fontFamily: _outlined, fontPackage: _package);
  static const autoAwesomeFilled = IconData(0xe65f, fontFamily: _solid, fontPackage: _package);
  static const autoAwesomeMosaic = IconData(0xe660, fontFamily: _outlined, fontPackage: _package);
  static const autoAwesomeMosaicFilled = IconData(0xe660, fontFamily: _solid, fontPackage: _package);
  static const backspace = IconData(0xe14a, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const backspaceFilled = IconData(0xe14a, fontFamily: _solid, fontPackage: _package, matchTextDirection: true);
  static const balance = IconData(0xeaf6, fontFamily: _outlined, fontPackage: _package);
  static const batteryAndroid1 = IconData(0xf30c, fontFamily: _outlined, fontPackage: _package);
  static const batteryAndroid2 = IconData(0xf30b, fontFamily: _outlined, fontPackage: _package);
  static const batteryAndroid3 = IconData(0xf30a, fontFamily: _outlined, fontPackage: _package);
  static const batteryAndroid4 = IconData(0xf309, fontFamily: _outlined, fontPackage: _package);
  static const batteryAndroid5 = IconData(0xf308, fontFamily: _outlined, fontPackage: _package);
  static const batteryAndroid6 = IconData(0xf307, fontFamily: _outlined, fontPackage: _package);
  static const batteryAndroidAlert = IconData(0xf306, fontFamily: _outlined, fontPackage: _package);
  static const batteryAndroidAlertFilled = IconData(0xf306, fontFamily: _solid, fontPackage: _package);
  static const batteryAndroidBolt = IconData(0xf305, fontFamily: _outlined, fontPackage: _package);
  static const batteryAndroidBoltFilled = IconData(0xf305, fontFamily: _solid, fontPackage: _package);
  static const batteryAndroidFull = IconData(0xf304, fontFamily: _outlined, fontPackage: _package);
  static const batteryAndroidPlus = IconData(0xf303, fontFamily: _outlined, fontPackage: _package);
  static const batteryAndroidPlusFilled = IconData(0xf303, fontFamily: _solid, fontPackage: _package);
  static const batteryAndroidQuestion = IconData(0xf302, fontFamily: _outlined, fontPackage: _package);
  static const batteryAndroidQuestionFilled = IconData(0xf302, fontFamily: _solid, fontPackage: _package);
  static const batteryAndroidShield = IconData(0xf300, fontFamily: _outlined, fontPackage: _package);
  static const batteryAndroidShieldFilled = IconData(0xf300, fontFamily: _solid, fontPackage: _package);
  static const bedtime = IconData(0xe1f9, fontFamily: _outlined, fontPackage: _package);
  static const bedtimeFilled = IconData(0xe1f9, fontFamily: _solid, fontPackage: _package);
  static const block = IconData(0xe033, fontFamily: _outlined, fontPackage: _package);
  static const blockFilled = IconData(0xe033, fontFamily: _solid, fontPackage: _package);
  static const bluetooth = IconData(0xe1a7, fontFamily: _outlined, fontPackage: _package);
  static const bluetoothConnected = IconData(0xe1a8, fontFamily: _outlined, fontPackage: _package);
  static const bluetoothDisabled = IconData(0xe1a9, fontFamily: _outlined, fontPackage: _package);
  static const blurOn = IconData(0xe3a5, fontFamily: _outlined, fontPackage: _package);
  static const brightness6 = IconData(0xe3ab, fontFamily: _outlined, fontPackage: _package);
  static const brightness6Filled = IconData(0xe3ab, fontFamily: _solid, fontPackage: _package);
  static const calculate = IconData(0xea5f, fontFamily: _outlined, fontPackage: _package);
  static const calculateFilled = IconData(0xea5f, fontFamily: _solid, fontPackage: _package);
  static const call = IconData(0xe0b0, fontFamily: _outlined, fontPackage: _package);
  static const callFilled = IconData(0xe0b0, fontFamily: _solid, fontPackage: _package);
  static const callReceived = IconData(0xe0b5, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const category = IconData(0xe574, fontFamily: _outlined, fontPackage: _package);
  static const categoryFilled = IconData(0xe574, fontFamily: _solid, fontPackage: _package);
  static const centerFocusStrong = IconData(0xe3b4, fontFamily: _outlined, fontPackage: _package);
  static const centerFocusStrongFilled = IconData(0xe3b4, fontFamily: _solid, fontPackage: _package);
  static const check = IconData(0xe5ca, fontFamily: _outlined, fontPackage: _package);
  static const checkBox = IconData(0xe834, fontFamily: _outlined, fontPackage: _package);
  static const checkBoxFilled = IconData(0xe834, fontFamily: _solid, fontPackage: _package);
  static const checkBoxOutlineBlank = IconData(0xe835, fontFamily: _outlined, fontPackage: _package);
  static const chevronLeft = IconData(0xe408, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const chevronRight = IconData(0xe409, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const cleaningServices = IconData(0xf0ff, fontFamily: _outlined, fontPackage: _package);
  static const cleaningServicesFilled = IconData(0xf0ff, fontFamily: _solid, fontPackage: _package);
  static const close = IconData(0xe14c, fontFamily: _outlined, fontPackage: _package);
  static const closeFullscreen = IconData(0xf1cf, fontFamily: _outlined, fontPackage: _package);
  static const code = IconData(0xe86f, fontFamily: _outlined, fontPackage: _package);
  static const computer = IconData(0xe30a, fontFamily: _outlined, fontPackage: _package);
  static const computerFilled = IconData(0xe30a, fontFamily: _solid, fontPackage: _package);
  static const contentCopy = IconData(0xe14d, fontFamily: _outlined, fontPackage: _package);
  static const contentCopyFilled = IconData(0xe14d, fontFamily: _solid, fontPackage: _package);
  static const contentPaste = IconData(0xe14f, fontFamily: _outlined, fontPackage: _package);
  static const contentPasteOff = IconData(0xe4f8, fontFamily: _outlined, fontPackage: _package);
  static const createNewFolder = IconData(0xe2cc, fontFamily: _outlined, fontPackage: _package);
  static const createNewFolderFilled = IconData(0xe2cc, fontFamily: _solid, fontPackage: _package);
  static const cropSquare = IconData(0xe3c1, fontFamily: _outlined, fontPackage: _package);
  static const cropSquareFilled = IconData(0xe3c1, fontFamily: _solid, fontPackage: _package);
  static const currencyExchange = IconData(0xeb70, fontFamily: _outlined, fontPackage: _package);
  static const darkMode = IconData(0xe51c, fontFamily: _outlined, fontPackage: _package);
  static const darkModeFilled = IconData(0xe51c, fontFamily: _solid, fontPackage: _package);
  static const dashboard = IconData(0xe871, fontFamily: _outlined, fontPackage: _package);
  static const dashboardFilled = IconData(0xe871, fontFamily: _solid, fontPackage: _package);
  static const delete = IconData(0xe872, fontFamily: _outlined, fontPackage: _package);
  static const deleteFilled = IconData(0xe872, fontFamily: _solid, fontPackage: _package);
  static const description = IconData(0xe873, fontFamily: _outlined, fontPackage: _package);
  static const descriptionFilled = IconData(0xe873, fontFamily: _solid, fontPackage: _package);
  static const desktopWindows = IconData(0xe30c, fontFamily: _outlined, fontPackage: _package);
  static const desktopWindowsFilled = IconData(0xe30c, fontFamily: _solid, fontPackage: _package);
  static const doNotDisturbOff = IconData(0xe643, fontFamily: _outlined, fontPackage: _package);
  static const doNotDisturbOffFilled = IconData(0xe643, fontFamily: _solid, fontPackage: _package);
  static const doNotDisturbOn = IconData(0xe15c, fontFamily: _outlined, fontPackage: _package);
  static const doNotDisturbOnFilled = IconData(0xe15c, fontFamily: _solid, fontPackage: _package);
  static const draft = IconData(0xe06f, fontFamily: _outlined, fontPackage: _package);
  static const draftFilled = IconData(0xe06f, fontFamily: _solid, fontPackage: _package);
  static const dragIndicator = IconData(0xe945, fontFamily: _outlined, fontPackage: _package);
  static const driveFileMove = IconData(0xe675, fontFamily: _outlined, fontPackage: _package);
  static const driveFileMoveFilled = IconData(0xe675, fontFamily: _solid, fontPackage: _package);
  static const driveFileRename = IconData(0xe676, fontFamily: _outlined, fontPackage: _package);
  static const driveFileRenameFilled = IconData(0xe676, fontFamily: _solid, fontPackage: _package);
  static const eco = IconData(0xea35, fontFamily: _outlined, fontPackage: _package);
  static const ecoFilled = IconData(0xea35, fontFamily: _solid, fontPackage: _package);
  static const edit = IconData(0xe150, fontFamily: _outlined, fontPackage: _package);
  static const editFilled = IconData(0xe150, fontFamily: _solid, fontPackage: _package);
  static const eject = IconData(0xe8fb, fontFamily: _outlined, fontPackage: _package);
  static const ejectFilled = IconData(0xe8fb, fontFamily: _solid, fontPackage: _package);
  static const emojiEmotions = IconData(0xe24e, fontFamily: _outlined, fontPackage: _package);
  static const emojiEmotionsFilled = IconData(0xe24e, fontFamily: _solid, fontPackage: _package);
  static const equalizer = IconData(0xe01d, fontFamily: _outlined, fontPackage: _package);
  static const error = IconData(0xe000, fontFamily: _outlined, fontPackage: _package);
  static const errorFilled = IconData(0xe000, fontFamily: _solid, fontPackage: _package);
  static const eventAvailable = IconData(0xe614, fontFamily: _outlined, fontPackage: _package);
  static const eventAvailableFilled = IconData(0xe614, fontFamily: _solid, fontPackage: _package);
  static const expandLess = IconData(0xe5ce, fontFamily: _outlined, fontPackage: _package);
  static const expandMore = IconData(0xe5cf, fontFamily: _outlined, fontPackage: _package);
  static const explore = IconData(0xe87a, fontFamily: _outlined, fontPackage: _package);
  static const exploreFilled = IconData(0xe87a, fontFamily: _solid, fontPackage: _package);
  static const extension = IconData(0xe87b, fontFamily: _outlined, fontPackage: _package);
  static const extensionFilled = IconData(0xe87b, fontFamily: _solid, fontPackage: _package);
  static const fastForward = IconData(0xe01f, fontFamily: _outlined, fontPackage: _package);
  static const fastForwardFilled = IconData(0xe01f, fontFamily: _solid, fontPackage: _package);
  static const fastRewind = IconData(0xe020, fontFamily: _outlined, fontPackage: _package);
  static const fastRewindFilled = IconData(0xe020, fontFamily: _solid, fontPackage: _package);
  static const fileCopy = IconData(0xe173, fontFamily: _outlined, fontPackage: _package);
  static const fileCopyFilled = IconData(0xe173, fontFamily: _solid, fontPackage: _package);
  static const filterCenterFocus = IconData(0xe3dc, fontFamily: _outlined, fontPackage: _package);
  static const filterCenterFocusFilled = IconData(0xe3dc, fontFamily: _solid, fontPackage: _package);
  static const filterNone = IconData(0xe3e0, fontFamily: _outlined, fontPackage: _package);
  static const filterNoneFilled = IconData(0xe3e0, fontFamily: _solid, fontPackage: _package);
  static const fingerprint = IconData(0xe90d, fontFamily: _outlined, fontPackage: _package);
  static const flare = IconData(0xe3e4, fontFamily: _outlined, fontPackage: _package);
  static const flashlightOn = IconData(0xf00b, fontFamily: _outlined, fontPackage: _package);
  static const flashlightOnFilled = IconData(0xf00b, fontFamily: _solid, fontPackage: _package);
  static const folder = IconData(0xe2c7, fontFamily: _outlined, fontPackage: _package);
  static const folderFilled = IconData(0xe2c7, fontFamily: _solid, fontPackage: _package);
  static const folderOpen = IconData(0xe2c8, fontFamily: _outlined, fontPackage: _package);
  static const folderOpenFilled = IconData(0xe2c8, fontFamily: _solid, fontPackage: _package);
  static const folderZip = IconData(0xeb2c, fontFamily: _outlined, fontPackage: _package);
  static const folderZipFilled = IconData(0xeb2c, fontFamily: _solid, fontPackage: _package);
  static const fullscreen = IconData(0xe5d0, fontFamily: _outlined, fontPackage: _package);
  static const fullscreenExit = IconData(0xe5d1, fontFamily: _outlined, fontPackage: _package);
  static const graphicEq = IconData(0xe1b8, fontFamily: _outlined, fontPackage: _package);
  static const gridView = IconData(0xe9b0, fontFamily: _outlined, fontPackage: _package);
  static const gridViewFilled = IconData(0xe9b0, fontFamily: _solid, fontPackage: _package);
  static const headphones = IconData(0xe310, fontFamily: _outlined, fontPackage: _package);
  static const headphonesFilled = IconData(0xe310, fontFamily: _solid, fontPackage: _package);
  static const help = IconData(0xe887, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const helpFilled = IconData(0xe887, fontFamily: _solid, fontPackage: _package, matchTextDirection: true);
  static const history = IconData(0xe28e, fontFamily: _outlined, fontPackage: _package);
  static const image = IconData(0xe251, fontFamily: _outlined, fontPackage: _package);
  static const imageFilled = IconData(0xe251, fontFamily: _solid, fontPackage: _package);
  static const info = IconData(0xe88e, fontFamily: _outlined, fontPackage: _package);
  static const infoFilled = IconData(0xe88e, fontFamily: _solid, fontPackage: _package);
  static const installMobile = IconData(0xe62a, fontFamily: _outlined, fontPackage: _package);
  static const installMobileFilled = IconData(0xe62a, fontFamily: _solid, fontPackage: _package);
  static const keyboard = IconData(0xe312, fontFamily: _outlined, fontPackage: _package);
  static const keyboardFilled = IconData(0xe312, fontFamily: _solid, fontPackage: _package);
  static const keyboardArrowDown = IconData(0xe313, fontFamily: _outlined, fontPackage: _package);
  static const layers = IconData(0xe53b, fontFamily: _outlined, fontPackage: _package);
  static const layersFilled = IconData(0xe53b, fontFamily: _solid, fontPackage: _package);
  static const lightMode = IconData(0xe518, fontFamily: _outlined, fontPackage: _package);
  static const lightModeFilled = IconData(0xe518, fontFamily: _solid, fontPackage: _package);
  static const lightbulb = IconData(0xe0f0, fontFamily: _outlined, fontPackage: _package);
  static const lightbulbFilled = IconData(0xe0f0, fontFamily: _solid, fontPackage: _package);
  static const link = IconData(0xe157, fontFamily: _outlined, fontPackage: _package);
  static const locationOn = IconData(0xe0c8, fontFamily: _outlined, fontPackage: _package);
  static const locationOnFilled = IconData(0xe0c8, fontFamily: _solid, fontPackage: _package);
  static const lock = IconData(0xe88d, fontFamily: _outlined, fontPackage: _package);
  static const lockFilled = IconData(0xe88d, fontFamily: _solid, fontPackage: _package);
  static const lockOpen = IconData(0xe898, fontFamily: _outlined, fontPackage: _package);
  static const lockOpenFilled = IconData(0xe898, fontFamily: _solid, fontPackage: _package);
  static const logout = IconData(0xe9ba, fontFamily: _outlined, fontPackage: _package);
  static const memory = IconData(0xe322, fontFamily: _outlined, fontPackage: _package);
  static const memoryFilled = IconData(0xe322, fontFamily: _solid, fontPackage: _package);
  static const mic = IconData(0xe029, fontFamily: _outlined, fontPackage: _package);
  static const micFilled = IconData(0xe029, fontFamily: _solid, fontPackage: _package);
  static const micOff = IconData(0xe02b, fontFamily: _outlined, fontPackage: _package);
  static const micOffFilled = IconData(0xe02b, fontFamily: _solid, fontPackage: _package);
  static const minimize = IconData(0xe931, fontFamily: _outlined, fontPackage: _package);
  static const mobile = IconData(0xe0d4, fontFamily: _outlined, fontPackage: _package);
  static const mobileFilled = IconData(0xe0d4, fontFamily: _solid, fontPackage: _package);
  static const mobileRotate = IconData(0xe1c1, fontFamily: _outlined, fontPackage: _package);
  static const mobileRotateFilled = IconData(0xe1c1, fontFamily: _solid, fontPackage: _package);
  static const mobileRotateLock = IconData(0xe1c0, fontFamily: _outlined, fontPackage: _package);
  static const mobileRotateLockFilled = IconData(0xe1c0, fontFamily: _solid, fontPackage: _package);
  static const mobileVibrate = IconData(0xe62d, fontFamily: _outlined, fontPackage: _package);
  static const mobileVibrateFilled = IconData(0xe62d, fontFamily: _solid, fontPackage: _package);
  static const monitor = IconData(0xef5b, fontFamily: _outlined, fontPackage: _package);
  static const monitorFilled = IconData(0xef5b, fontFamily: _solid, fontPackage: _package);
  static const mood = IconData(0xe24e, fontFamily: _outlined, fontPackage: _package);
  static const moodFilled = IconData(0xe24e, fontFamily: _solid, fontPackage: _package);
  static const moreHoriz = IconData(0xe5d3, fontFamily: _outlined, fontPackage: _package);
  static const moreVert = IconData(0xe5d4, fontFamily: _outlined, fontPackage: _package);
  static const mouse = IconData(0xe323, fontFamily: _outlined, fontPackage: _package);
  static const mouseFilled = IconData(0xe323, fontFamily: _solid, fontPackage: _package);
  static const moveDown = IconData(0xeb61, fontFamily: _outlined, fontPackage: _package);
  static const movie = IconData(0xe02c, fontFamily: _outlined, fontPackage: _package);
  static const movieFilled = IconData(0xe02c, fontFamily: _solid, fontPackage: _package);
  static const musicNote = IconData(0xe3a1, fontFamily: _outlined, fontPackage: _package);
  static const musicOff = IconData(0xe440, fontFamily: _outlined, fontPackage: _package);
  static const networkCell = IconData(0xe1b9, fontFamily: _outlined, fontPackage: _package);
  static const networkWifi1Bar = IconData(0xebe4, fontFamily: _outlined, fontPackage: _package);
  static const networkWifi2Bar = IconData(0xebd6, fontFamily: _outlined, fontPackage: _package);
  static const networkWifi3Bar = IconData(0xebe1, fontFamily: _outlined, fontPackage: _package);
  static const north = IconData(0xf1e0, fontFamily: _outlined, fontPackage: _package);
  static const noteAdd = IconData(0xe89c, fontFamily: _outlined, fontPackage: _package);
  static const noteAddFilled = IconData(0xe89c, fontFamily: _solid, fontPackage: _package);
  static const notes = IconData(0xe26c, fontFamily: _outlined, fontPackage: _package);
  static const notifications = IconData(0xe7f4, fontFamily: _outlined, fontPackage: _package);
  static const notificationsFilled = IconData(0xe7f4, fontFamily: _solid, fontPackage: _package);
  static const notificationsActive = IconData(0xe7f7, fontFamily: _outlined, fontPackage: _package);
  static const notificationsActiveFilled = IconData(0xe7f7, fontFamily: _solid, fontPackage: _package);
  static const notificationsOff = IconData(0xe7f6, fontFamily: _outlined, fontPackage: _package);
  static const notificationsOffFilled = IconData(0xe7f6, fontFamily: _solid, fontPackage: _package);
  static const opacity = IconData(0xe91c, fontFamily: _outlined, fontPackage: _package);
  static const openInFull = IconData(0xf1ce, fontFamily: _outlined, fontPackage: _package);
  static const openInNew = IconData(0xe895, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const openWith = IconData(0xe89f, fontFamily: _outlined, fontPackage: _package);
  static const output = IconData(0xebbe, fontFamily: _outlined, fontPackage: _package);
  static const palette = IconData(0xe3b7, fontFamily: _outlined, fontPackage: _package);
  static const paletteFilled = IconData(0xe3b7, fontFamily: _solid, fontPackage: _package);
  static const pause = IconData(0xe034, fontFamily: _outlined, fontPackage: _package);
  static const pauseFilled = IconData(0xe034, fontFamily: _solid, fontPackage: _package);
  static const pictureAsPdf = IconData(0xe415, fontFamily: _outlined, fontPackage: _package);
  static const pictureAsPdfFilled = IconData(0xe415, fontFamily: _solid, fontPackage: _package);
  static const pin = IconData(0xf045, fontFamily: _outlined, fontPackage: _package);
  static const pinFilled = IconData(0xf045, fontFamily: _solid, fontPackage: _package);
  static const playArrow = IconData(0xe037, fontFamily: _outlined, fontPackage: _package);
  static const playArrowFilled = IconData(0xe037, fontFamily: _solid, fontPackage: _package);
  static const plusOne = IconData(0xe3cd, fontFamily: _outlined, fontPackage: _package);
  static const powerSettingsNew = IconData(0xe8ac, fontFamily: _outlined, fontPackage: _package);
  static const priorityHigh = IconData(0xe645, fontFamily: _outlined, fontPackage: _package);
  static const pushPin = IconData(0xf10d, fontFamily: _outlined, fontPackage: _package);
  static const pushPinFilled = IconData(0xf10d, fontFamily: _solid, fontPackage: _package);
  static const radioButtonChecked = IconData(0xe837, fontFamily: _outlined, fontPackage: _package);
  static const radioButtonUnchecked = IconData(0xe836, fontFamily: _outlined, fontPackage: _package);
  static const refresh = IconData(0xe5d5, fontFamily: _outlined, fontPackage: _package);
  static const remove = IconData(0xe15b, fontFamily: _outlined, fontPackage: _package);
  static const removeCircle = IconData(0xe15c, fontFamily: _outlined, fontPackage: _package);
  static const removeCircleFilled = IconData(0xe15c, fontFamily: _solid, fontPackage: _package);
  static const restartAlt = IconData(0xf053, fontFamily: _outlined, fontPackage: _package);
  static const schedule = IconData(0xe192, fontFamily: _outlined, fontPackage: _package);
  static const scheduleFilled = IconData(0xe192, fontFamily: _solid, fontPackage: _package);
  static const screenRecord = IconData(0xf679, fontFamily: _outlined, fontPackage: _package);
  static const screenshotMonitor = IconData(0xec08, fontFamily: _outlined, fontPackage: _package);
  static const screenshotMonitorFilled = IconData(0xec08, fontFamily: _solid, fontPackage: _package);
  static const search = IconData(0xe8b6, fontFamily: _outlined, fontPackage: _package);
  static const selectAll = IconData(0xe162, fontFamily: _outlined, fontPackage: _package);
  static const send = IconData(0xe163, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const sendFilled = IconData(0xe163, fontFamily: _solid, fontPackage: _package, matchTextDirection: true);
  static const settings = IconData(0xe8b8, fontFamily: _outlined, fontPackage: _package);
  static const settingsFilled = IconData(0xe8b8, fontFamily: _solid, fontPackage: _package);
  static const signalCellularAlt = IconData(0xe202, fontFamily: _outlined, fontPackage: _package);
  static const signalCellularOff = IconData(0xe1d0, fontFamily: _outlined, fontPackage: _package);
  static const signalCellularOffFilled = IconData(0xe1d0, fontFamily: _solid, fontPackage: _package);
  static const signalWifi0Bar = IconData(0xf0b0, fontFamily: _outlined, fontPackage: _package);
  static const signalWifi4Bar = IconData(0xe1d8, fontFamily: _outlined, fontPackage: _package);
  static const skipNext = IconData(0xe044, fontFamily: _outlined, fontPackage: _package);
  static const skipNextFilled = IconData(0xe044, fontFamily: _solid, fontPackage: _package);
  static const skipPrevious = IconData(0xe045, fontFamily: _outlined, fontPackage: _package);
  static const skipPreviousFilled = IconData(0xe045, fontFamily: _solid, fontPackage: _package);
  static const slideshow = IconData(0xe41b, fontFamily: _outlined, fontPackage: _package);
  static const slideshowFilled = IconData(0xe41b, fontFamily: _solid, fontPackage: _package);
  static const sort = IconData(0xe164, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const sortByAlpha = IconData(0xe053, fontFamily: _outlined, fontPackage: _package);
  static const speaker = IconData(0xe32d, fontFamily: _outlined, fontPackage: _package);
  static const speakerFilled = IconData(0xe32d, fontFamily: _solid, fontPackage: _package);
  static const speed = IconData(0xe9e4, fontFamily: _outlined, fontPackage: _package);
  static const speedFilled = IconData(0xe9e4, fontFamily: _solid, fontPackage: _package);
  static const sportsEsports = IconData(0xe6ec, fontFamily: _outlined, fontPackage: _package);
  static const sportsEsportsFilled = IconData(0xe6ec, fontFamily: _solid, fontPackage: _package);
  static const stop = IconData(0xe047, fontFamily: _outlined, fontPackage: _package);
  static const stopFilled = IconData(0xe047, fontFamily: _solid, fontPackage: _package);
  static const stopCircle = IconData(0xef71, fontFamily: _outlined, fontPackage: _package);
  static const stopCircleFilled = IconData(0xef71, fontFamily: _solid, fontPackage: _package);
  static const straighten = IconData(0xe41c, fontFamily: _outlined, fontPackage: _package);
  static const straightenFilled = IconData(0xe41c, fontFamily: _solid, fontPackage: _package);
  static const symbol3dRotation = IconData(0xe84d, fontFamily: _outlined, fontPackage: _package);
  static const tab = IconData(0xe8d8, fontFamily: _outlined, fontPackage: _package);
  static const tabFilled = IconData(0xe8d8, fontFamily: _solid, fontPackage: _package);
  static const tableChart = IconData(0xe265, fontFamily: _outlined, fontPackage: _package);
  static const tableChartFilled = IconData(0xe265, fontFamily: _solid, fontPackage: _package);
  static const terminal = IconData(0xeb8e, fontFamily: _outlined, fontPackage: _package);
  static const timer = IconData(0xe425, fontFamily: _outlined, fontPackage: _package);
  static const timerFilled = IconData(0xe425, fontFamily: _solid, fontPackage: _package);
  static const touchApp = IconData(0xe913, fontFamily: _outlined, fontPackage: _package);
  static const touchAppFilled = IconData(0xe913, fontFamily: _solid, fontPackage: _package);
  static const travelExplore = IconData(0xe2db, fontFamily: _outlined, fontPackage: _package);
  static const tune = IconData(0xe429, fontFamily: _outlined, fontPackage: _package);
  static const tv = IconData(0xe333, fontFamily: _outlined, fontPackage: _package);
  static const tvFilled = IconData(0xe333, fontFamily: _solid, fontPackage: _package);
  static const unarchive = IconData(0xe169, fontFamily: _outlined, fontPackage: _package);
  static const unarchiveFilled = IconData(0xe169, fontFamily: _solid, fontPackage: _package);
  static const undo = IconData(0xe166, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const unfoldLess = IconData(0xe5d6, fontFamily: _outlined, fontPackage: _package);
  static const unfoldMore = IconData(0xe5d7, fontFamily: _outlined, fontPackage: _package);
  static const usb = IconData(0xe1e0, fontFamily: _outlined, fontPackage: _package);
  static const verifiedUser = IconData(0xe8e8, fontFamily: _outlined, fontPackage: _package);
  static const verifiedUserFilled = IconData(0xe8e8, fontFamily: _solid, fontPackage: _package);
  static const viewCarousel = IconData(0xe8eb, fontFamily: _outlined, fontPackage: _package);
  static const viewCarouselFilled = IconData(0xe8eb, fontFamily: _solid, fontPackage: _package);
  static const viewQuilt = IconData(0xe8f1, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const viewQuiltFilled = IconData(0xe8f1, fontFamily: _solid, fontPackage: _package, matchTextDirection: true);
  static const viewStream = IconData(0xe8f2, fontFamily: _outlined, fontPackage: _package);
  static const viewStreamFilled = IconData(0xe8f2, fontFamily: _solid, fontPackage: _package);
  static const visibility = IconData(0xe417, fontFamily: _outlined, fontPackage: _package);
  static const visibilityFilled = IconData(0xe417, fontFamily: _solid, fontPackage: _package);
  static const visibilityOff = IconData(0xe8f5, fontFamily: _outlined, fontPackage: _package);
  static const visibilityOffFilled = IconData(0xe8f5, fontFamily: _solid, fontPackage: _package);
  static const volumeDown = IconData(0xe04d, fontFamily: _outlined, fontPackage: _package);
  static const volumeDownFilled = IconData(0xe04d, fontFamily: _solid, fontPackage: _package);
  static const volumeOff = IconData(0xe04f, fontFamily: _outlined, fontPackage: _package);
  static const volumeOffFilled = IconData(0xe04f, fontFamily: _solid, fontPackage: _package);
  static const volumeUp = IconData(0xe050, fontFamily: _outlined, fontPackage: _package);
  static const volumeUpFilled = IconData(0xe050, fontFamily: _solid, fontPackage: _package);
  static const wallpaper = IconData(0xe1bc, fontFamily: _outlined, fontPackage: _package);
  static const waves = IconData(0xe176, fontFamily: _outlined, fontPackage: _package);
  static const wbTwilight = IconData(0xe1c6, fontFamily: _outlined, fontPackage: _package);
  static const wbTwilightFilled = IconData(0xe1c6, fontFamily: _solid, fontPackage: _package);
  static const webAsset = IconData(0xe069, fontFamily: _outlined, fontPackage: _package);
  static const widgets = IconData(0xe1bd, fontFamily: _outlined, fontPackage: _package);
  static const widgetsFilled = IconData(0xe1bd, fontFamily: _solid, fontPackage: _package);
  static const wifi = IconData(0xe63e, fontFamily: _outlined, fontPackage: _package);
  static const wifiOff = IconData(0xe648, fontFamily: _outlined, fontPackage: _package);
  static const workspaces = IconData(0xe1a0, fontFamily: _outlined, fontPackage: _package);
  static const workspacesFilled = IconData(0xe1a0, fontFamily: _solid, fontPackage: _package);
  static const zoomOutMap = IconData(0xe56b, fontFamily: _outlined, fontPackage: _package);

  /// The filled drawing of each symbol that has one, by its code.
  static const Map<int, IconData> _filled = {
    0xe146: addBoxFilled,
    0xe1fe: addToHomeScreenFilled,
    0xef42: articleFilled,
    0xe65f: autoAwesomeFilled,
    0xe660: autoAwesomeMosaicFilled,
    0xe14a: backspaceFilled,
    0xf306: batteryAndroidAlertFilled,
    0xf305: batteryAndroidBoltFilled,
    0xf303: batteryAndroidPlusFilled,
    0xf302: batteryAndroidQuestionFilled,
    0xf300: batteryAndroidShieldFilled,
    0xe1f9: bedtimeFilled,
    0xe033: blockFilled,
    0xe3ab: brightness6Filled,
    0xea5f: calculateFilled,
    0xe0b0: callFilled,
    0xe574: categoryFilled,
    0xe3b4: centerFocusStrongFilled,
    0xe834: checkBoxFilled,
    0xf0ff: cleaningServicesFilled,
    0xe30a: computerFilled,
    0xe14d: contentCopyFilled,
    0xe2cc: createNewFolderFilled,
    0xe3c1: cropSquareFilled,
    0xe51c: darkModeFilled,
    0xe871: dashboardFilled,
    0xe872: deleteFilled,
    0xe873: descriptionFilled,
    0xe30c: desktopWindowsFilled,
    0xe643: doNotDisturbOffFilled,
    0xe15c: doNotDisturbOnFilled,
    0xe06f: draftFilled,
    0xe675: driveFileMoveFilled,
    0xe676: driveFileRenameFilled,
    0xea35: ecoFilled,
    0xe150: editFilled,
    0xe8fb: ejectFilled,
    0xe24e: emojiEmotionsFilled,
    0xe000: errorFilled,
    0xe614: eventAvailableFilled,
    0xe87a: exploreFilled,
    0xe87b: extensionFilled,
    0xe01f: fastForwardFilled,
    0xe020: fastRewindFilled,
    0xe173: fileCopyFilled,
    0xe3dc: filterCenterFocusFilled,
    0xe3e0: filterNoneFilled,
    0xf00b: flashlightOnFilled,
    0xe2c7: folderFilled,
    0xe2c8: folderOpenFilled,
    0xeb2c: folderZipFilled,
    0xe9b0: gridViewFilled,
    0xe310: headphonesFilled,
    0xe887: helpFilled,
    0xe251: imageFilled,
    0xe88e: infoFilled,
    0xe62a: installMobileFilled,
    0xe312: keyboardFilled,
    0xe53b: layersFilled,
    0xe518: lightModeFilled,
    0xe0f0: lightbulbFilled,
    0xe0c8: locationOnFilled,
    0xe88d: lockFilled,
    0xe898: lockOpenFilled,
    0xe322: memoryFilled,
    0xe029: micFilled,
    0xe02b: micOffFilled,
    0xe0d4: mobileFilled,
    0xe1c1: mobileRotateFilled,
    0xe1c0: mobileRotateLockFilled,
    0xe62d: mobileVibrateFilled,
    0xef5b: monitorFilled,
    0xe323: mouseFilled,
    0xe02c: movieFilled,
    0xe89c: noteAddFilled,
    0xe7f4: notificationsFilled,
    0xe7f7: notificationsActiveFilled,
    0xe7f6: notificationsOffFilled,
    0xe3b7: paletteFilled,
    0xe034: pauseFilled,
    0xe415: pictureAsPdfFilled,
    0xf045: pinFilled,
    0xe037: playArrowFilled,
    0xf10d: pushPinFilled,
    0xe192: scheduleFilled,
    0xec08: screenshotMonitorFilled,
    0xe163: sendFilled,
    0xe8b8: settingsFilled,
    0xe1d0: signalCellularOffFilled,
    0xe044: skipNextFilled,
    0xe045: skipPreviousFilled,
    0xe41b: slideshowFilled,
    0xe32d: speakerFilled,
    0xe9e4: speedFilled,
    0xe6ec: sportsEsportsFilled,
    0xe047: stopFilled,
    0xef71: stopCircleFilled,
    0xe41c: straightenFilled,
    0xe8d8: tabFilled,
    0xe265: tableChartFilled,
    0xe425: timerFilled,
    0xe913: touchAppFilled,
    0xe333: tvFilled,
    0xe169: unarchiveFilled,
    0xe8e8: verifiedUserFilled,
    0xe8eb: viewCarouselFilled,
    0xe8f1: viewQuiltFilled,
    0xe8f2: viewStreamFilled,
    0xe417: visibilityFilled,
    0xe8f5: visibilityOffFilled,
    0xe04d: volumeDownFilled,
    0xe04f: volumeOffFilled,
    0xe050: volumeUpFilled,
    0xe1c6: wbTwilightFilled,
    0xe1bd: widgetsFilled,
    0xe1a0: workspacesFilled,
  };
}
