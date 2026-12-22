import 'package:flutter/widgets.dart' show IconData;

const _package = 'denial_desktop_material_you';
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
  static const addToHomeScreen = IconData(0xe1fe, fontFamily: _outlined, fontPackage: _package);
  static const addToHomeScreenFilled = IconData(0xe1fe, fontFamily: _solid, fontPackage: _package);
  static const adminPanelSettings = IconData(0xef3d, fontFamily: _outlined, fontPackage: _package);
  static const adminPanelSettingsFilled = IconData(0xef3d, fontFamily: _solid, fontPackage: _package);
  static const airplanemodeActive = IconData(0xe195, fontFamily: _outlined, fontPackage: _package);
  static const alignHorizontalCenter = IconData(0xe00f, fontFamily: _outlined, fontPackage: _package);
  static const alignVerticalCenter = IconData(0xe011, fontFamily: _outlined, fontPackage: _package);
  static const android = IconData(0xe859, fontFamily: _outlined, fontPackage: _package);
  static const apps = IconData(0xe5c3, fontFamily: _outlined, fontPackage: _package);
  static const arrowBack = IconData(0xe5c4, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const arrowForward = IconData(0xe5c8, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const autoMode = IconData(0xec20, fontFamily: _outlined, fontPackage: _package);
  static const backHand = IconData(0xe764, fontFamily: _outlined, fontPackage: _package);
  static const backHandFilled = IconData(0xe764, fontFamily: _solid, fontPackage: _package);
  static const backspace = IconData(0xe14a, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const backspaceFilled = IconData(0xe14a, fontFamily: _solid, fontPackage: _package, matchTextDirection: true);
  static const balance = IconData(0xeaf6, fontFamily: _outlined, fontPackage: _package);
  static const batteryAndroidFull = IconData(0xf304, fontFamily: _outlined, fontPackage: _package);
  static const batteryAndroidShield = IconData(0xf300, fontFamily: _outlined, fontPackage: _package);
  static const batteryAndroidShieldFilled = IconData(0xf300, fontFamily: _solid, fontPackage: _package);
  static const bedtime = IconData(0xe1f9, fontFamily: _outlined, fontPackage: _package);
  static const bedtimeFilled = IconData(0xe1f9, fontFamily: _solid, fontPackage: _package);
  static const block = IconData(0xe033, fontFamily: _outlined, fontPackage: _package);
  static const blockFilled = IconData(0xe033, fontFamily: _solid, fontPackage: _package);
  static const bluetooth = IconData(0xe1a7, fontFamily: _outlined, fontPackage: _package);
  static const bluetoothDisabled = IconData(0xe1a9, fontFamily: _outlined, fontPackage: _package);
  static const bluetoothSearching = IconData(0xe1aa, fontFamily: _outlined, fontPackage: _package);
  static const bolt = IconData(0xea0b, fontFamily: _outlined, fontPackage: _package);
  static const boltFilled = IconData(0xea0b, fontFamily: _solid, fontPackage: _package);
  static const brightness6 = IconData(0xe3ab, fontFamily: _outlined, fontPackage: _package);
  static const brightness6Filled = IconData(0xe3ab, fontFamily: _solid, fontPackage: _package);
  static const brightnessAuto = IconData(0xe1ab, fontFamily: _outlined, fontPackage: _package);
  static const brightnessAutoFilled = IconData(0xe1ab, fontFamily: _solid, fontPackage: _package);
  static const brokenImage = IconData(0xe3ad, fontFamily: _outlined, fontPackage: _package);
  static const brokenImageFilled = IconData(0xe3ad, fontFamily: _solid, fontPackage: _package);
  static const business = IconData(0xe0af, fontFamily: _outlined, fontPackage: _package);
  static const cable = IconData(0xefe6, fontFamily: _outlined, fontPackage: _package);
  static const call = IconData(0xe0b0, fontFamily: _outlined, fontPackage: _package);
  static const callFilled = IconData(0xe0b0, fontFamily: _solid, fontPackage: _package);
  static const centerFocusStrong = IconData(0xe3b4, fontFamily: _outlined, fontPackage: _package);
  static const centerFocusStrongFilled = IconData(0xe3b4, fontFamily: _solid, fontPackage: _package);
  static const check = IconData(0xe5ca, fontFamily: _outlined, fontPackage: _package);
  static const chevronLeft = IconData(0xe408, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const chevronRight = IconData(0xe409, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const circle = IconData(0xef4a, fontFamily: _outlined, fontPackage: _package);
  static const circleFilled = IconData(0xef4a, fontFamily: _solid, fontPackage: _package);
  static const clearAll = IconData(0xe0b8, fontFamily: _outlined, fontPackage: _package);
  static const close = IconData(0xe14c, fontFamily: _outlined, fontPackage: _package);
  static const cloudOff = IconData(0xe2c1, fontFamily: _outlined, fontPackage: _package);
  static const cloudOffFilled = IconData(0xe2c1, fontFamily: _solid, fontPackage: _package);
  static const compare = IconData(0xe3b9, fontFamily: _outlined, fontPackage: _package);
  static const computer = IconData(0xe30a, fontFamily: _outlined, fontPackage: _package);
  static const computerFilled = IconData(0xe30a, fontFamily: _solid, fontPackage: _package);
  static const contentCopy = IconData(0xe14d, fontFamily: _outlined, fontPackage: _package);
  static const contentCopyFilled = IconData(0xe14d, fontFamily: _solid, fontPackage: _package);
  static const contentCut = IconData(0xe14e, fontFamily: _outlined, fontPackage: _package);
  static const contentPaste = IconData(0xe14f, fontFamily: _outlined, fontPackage: _package);
  static const contentPasteOff = IconData(0xe4f8, fontFamily: _outlined, fontPackage: _package);
  static const darkMode = IconData(0xe51c, fontFamily: _outlined, fontPackage: _package);
  static const darkModeFilled = IconData(0xe51c, fontFamily: _solid, fontPackage: _package);
  static const dashboardCustomize = IconData(0xe99b, fontFamily: _outlined, fontPackage: _package);
  static const dashboardCustomizeFilled = IconData(0xe99b, fontFamily: _solid, fontPackage: _package);
  static const delete = IconData(0xe872, fontFamily: _outlined, fontPackage: _package);
  static const deleteFilled = IconData(0xe872, fontFamily: _solid, fontPackage: _package);
  static const desktopAccessDisabled = IconData(0xe99d, fontFamily: _outlined, fontPackage: _package);
  static const desktopAccessDisabledFilled = IconData(0xe99d, fontFamily: _solid, fontPackage: _package);
  static const desktopWindows = IconData(0xe30c, fontFamily: _outlined, fontPackage: _package);
  static const desktopWindowsFilled = IconData(0xe30c, fontFamily: _solid, fontPackage: _package);
  static const developerBoard = IconData(0xe30d, fontFamily: _outlined, fontPackage: _package);
  static const developerBoardFilled = IconData(0xe30d, fontFamily: _solid, fontPackage: _package);
  static const dialpad = IconData(0xe0bc, fontFamily: _outlined, fontPackage: _package);
  static const directionsCar = IconData(0xe531, fontFamily: _outlined, fontPackage: _package);
  static const directionsCarFilled = IconData(0xe531, fontFamily: _solid, fontPackage: _package);
  static const doNotDisturbOn = IconData(0xe15c, fontFamily: _outlined, fontPackage: _package);
  static const doNotDisturbOnFilled = IconData(0xe15c, fontFamily: _solid, fontPackage: _package);
  static const dock = IconData(0xe30e, fontFamily: _outlined, fontPackage: _package);
  static const dockFilled = IconData(0xe30e, fontFamily: _solid, fontPackage: _package);
  static const draft = IconData(0xe06f, fontFamily: _outlined, fontPackage: _package);
  static const draftFilled = IconData(0xe06f, fontFamily: _solid, fontPackage: _package);
  static const emojiEmotions = IconData(0xe24e, fontFamily: _outlined, fontPackage: _package);
  static const emojiEmotionsFilled = IconData(0xe24e, fontFamily: _solid, fontPackage: _package);
  static const emojiEvents = IconData(0xe71a, fontFamily: _outlined, fontPackage: _package);
  static const emojiEventsFilled = IconData(0xe71a, fontFamily: _solid, fontPackage: _package);
  static const emojiFoodBeverage = IconData(0xea1b, fontFamily: _outlined, fontPackage: _package);
  static const emojiFoodBeverageFilled = IconData(0xea1b, fontFamily: _solid, fontPackage: _package);
  static const emojiNature = IconData(0xea1c, fontFamily: _outlined, fontPackage: _package);
  static const emojiNatureFilled = IconData(0xea1c, fontFamily: _solid, fontPackage: _package);
  static const emojiObjects = IconData(0xea24, fontFamily: _outlined, fontPackage: _package);
  static const emojiObjectsFilled = IconData(0xea24, fontFamily: _solid, fontPackage: _package);
  static const emojiPeople = IconData(0xea1d, fontFamily: _outlined, fontPackage: _package);
  static const emojiSymbols = IconData(0xea1e, fontFamily: _outlined, fontPackage: _package);
  static const energySavingsLeaf = IconData(0xec1a, fontFamily: _outlined, fontPackage: _package);
  static const energySavingsLeafFilled = IconData(0xec1a, fontFamily: _solid, fontPackage: _package);
  static const error = IconData(0xe000, fontFamily: _outlined, fontPackage: _package);
  static const errorFilled = IconData(0xe000, fontFamily: _solid, fontPackage: _package);
  static const expandLess = IconData(0xe5ce, fontFamily: _outlined, fontPackage: _package);
  static const expandMore = IconData(0xe5cf, fontFamily: _outlined, fontPackage: _package);
  static const extension = IconData(0xe87b, fontFamily: _outlined, fontPackage: _package);
  static const extensionFilled = IconData(0xe87b, fontFamily: _solid, fontPackage: _package);
  static const fingerprint = IconData(0xe90d, fontFamily: _outlined, fontPackage: _package);
  static const firstPage = IconData(0xe5dc, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const flag = IconData(0xe153, fontFamily: _outlined, fontPackage: _package);
  static const flagFilled = IconData(0xe153, fontFamily: _solid, fontPackage: _package);
  static const flashlightOn = IconData(0xf00b, fontFamily: _outlined, fontPackage: _package);
  static const flashlightOnFilled = IconData(0xf00b, fontFamily: _solid, fontPackage: _package);
  static const folder = IconData(0xe2c7, fontFamily: _outlined, fontPackage: _package);
  static const folderFilled = IconData(0xe2c7, fontFamily: _solid, fontPackage: _package);
  static const folderOff = IconData(0xeb83, fontFamily: _outlined, fontPackage: _package);
  static const folderOffFilled = IconData(0xeb83, fontFamily: _solid, fontPackage: _package);
  static const gamepad = IconData(0xe021, fontFamily: _outlined, fontPackage: _package);
  static const gamepadFilled = IconData(0xe021, fontFamily: _solid, fontPackage: _package);
  static const graphicEq = IconData(0xe1b8, fontFamily: _outlined, fontPackage: _package);
  static const gridView = IconData(0xe9b0, fontFamily: _outlined, fontPackage: _package);
  static const gridViewFilled = IconData(0xe9b0, fontFamily: _solid, fontPackage: _package);
  static const headphones = IconData(0xe310, fontFamily: _outlined, fontPackage: _package);
  static const headphonesFilled = IconData(0xe310, fontFamily: _solid, fontPackage: _package);
  static const height = IconData(0xea16, fontFamily: _outlined, fontPackage: _package);
  static const history = IconData(0xe28e, fontFamily: _outlined, fontPackage: _package);
  static const image = IconData(0xe251, fontFamily: _outlined, fontPackage: _package);
  static const imageFilled = IconData(0xe251, fontFamily: _solid, fontPackage: _package);
  static const imageSearch = IconData(0xe43f, fontFamily: _outlined, fontPackage: _package);
  static const imageSearchFilled = IconData(0xe43f, fontFamily: _solid, fontPackage: _package);
  static const info = IconData(0xe88e, fontFamily: _outlined, fontPackage: _package);
  static const infoFilled = IconData(0xe88e, fontFamily: _solid, fontPackage: _package);
  static const installMobile = IconData(0xe62a, fontFamily: _outlined, fontPackage: _package);
  static const installMobileFilled = IconData(0xe62a, fontFamily: _solid, fontPackage: _package);
  static const interests = IconData(0xe7c8, fontFamily: _outlined, fontPackage: _package);
  static const interestsFilled = IconData(0xe7c8, fontFamily: _solid, fontPackage: _package);
  static const key = IconData(0xe73c, fontFamily: _outlined, fontPackage: _package);
  static const keyFilled = IconData(0xe73c, fontFamily: _solid, fontPackage: _package);
  static const keyboard = IconData(0xe312, fontFamily: _outlined, fontPackage: _package);
  static const keyboardFilled = IconData(0xe312, fontFamily: _solid, fontPackage: _package);
  static const keyboardArrowDown = IconData(0xe313, fontFamily: _outlined, fontPackage: _package);
  static const keyboardArrowLeft = IconData(0xe314, fontFamily: _outlined, fontPackage: _package);
  static const keyboardArrowRight = IconData(0xe315, fontFamily: _outlined, fontPackage: _package);
  static const keyboardArrowUp = IconData(0xe316, fontFamily: _outlined, fontPackage: _package);
  static const keyboardCapslock = IconData(0xe318, fontFamily: _outlined, fontPackage: _package);
  static const keyboardDoubleArrowDown = IconData(0xead0, fontFamily: _outlined, fontPackage: _package);
  static const keyboardDoubleArrowLeft = IconData(0xeac3, fontFamily: _outlined, fontPackage: _package);
  static const keyboardDoubleArrowRight = IconData(0xeac9, fontFamily: _outlined, fontPackage: _package);
  static const keyboardDoubleArrowUp = IconData(0xeacf, fontFamily: _outlined, fontPackage: _package);
  static const keyboardReturn = IconData(0xe31b, fontFamily: _outlined, fontPackage: _package);
  static const keyboardTab = IconData(0xe31c, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const language = IconData(0xe894, fontFamily: _outlined, fontPackage: _package);
  static const lastPage = IconData(0xe5dd, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const lightMode = IconData(0xe518, fontFamily: _outlined, fontPackage: _package);
  static const lightModeFilled = IconData(0xe518, fontFamily: _solid, fontPackage: _package);
  static const link = IconData(0xe157, fontFamily: _outlined, fontPackage: _package);
  static const linkOff = IconData(0xe16f, fontFamily: _outlined, fontPackage: _package);
  static const locationOn = IconData(0xe0c8, fontFamily: _outlined, fontPackage: _package);
  static const locationOnFilled = IconData(0xe0c8, fontFamily: _solid, fontPackage: _package);
  static const lock = IconData(0xe88d, fontFamily: _outlined, fontPackage: _package);
  static const lockFilled = IconData(0xe88d, fontFamily: _solid, fontPackage: _package);
  static const lockOpen = IconData(0xe898, fontFamily: _outlined, fontPackage: _package);
  static const lockOpenFilled = IconData(0xe898, fontFamily: _solid, fontPackage: _package);
  static const login = IconData(0xea77, fontFamily: _outlined, fontPackage: _package);
  static const logout = IconData(0xe9ba, fontFamily: _outlined, fontPackage: _package);
  static const markUnreadChatAlt = IconData(0xeb9d, fontFamily: _outlined, fontPackage: _package);
  static const markUnreadChatAltFilled = IconData(0xeb9d, fontFamily: _solid, fontPackage: _package);
  static const memory = IconData(0xe322, fontFamily: _outlined, fontPackage: _package);
  static const memoryFilled = IconData(0xe322, fontFamily: _solid, fontPackage: _package);
  static const mic = IconData(0xe029, fontFamily: _outlined, fontPackage: _package);
  static const micFilled = IconData(0xe029, fontFamily: _solid, fontPackage: _package);
  static const micOff = IconData(0xe02b, fontFamily: _outlined, fontPackage: _package);
  static const micOffFilled = IconData(0xe02b, fontFamily: _solid, fontPackage: _package);
  static const mobile = IconData(0xe0d4, fontFamily: _outlined, fontPackage: _package);
  static const mobileFilled = IconData(0xe0d4, fontFamily: _solid, fontPackage: _package);
  static const mobileCancel = IconData(0xe0db, fontFamily: _outlined, fontPackage: _package);
  static const mobileCancelFilled = IconData(0xe0db, fontFamily: _solid, fontPackage: _package);
  static const mobileRotate = IconData(0xe1c1, fontFamily: _outlined, fontPackage: _package);
  static const mobileRotateFilled = IconData(0xe1c1, fontFamily: _solid, fontPackage: _package);
  static const mobileRotateLock = IconData(0xe1c0, fontFamily: _outlined, fontPackage: _package);
  static const mobileRotateLockFilled = IconData(0xe1c0, fontFamily: _solid, fontPackage: _package);
  static const mobileVibrate = IconData(0xe62d, fontFamily: _outlined, fontPackage: _package);
  static const mobileVibrateFilled = IconData(0xe62d, fontFamily: _solid, fontPackage: _package);
  static const monitor = IconData(0xef5b, fontFamily: _outlined, fontPackage: _package);
  static const monitorFilled = IconData(0xef5b, fontFamily: _solid, fontPackage: _package);
  static const moreHoriz = IconData(0xe5d3, fontFamily: _outlined, fontPackage: _package);
  static const mouse = IconData(0xe323, fontFamily: _outlined, fontPackage: _package);
  static const mouseFilled = IconData(0xe323, fontFamily: _solid, fontPackage: _package);
  static const musicNote = IconData(0xe3a1, fontFamily: _outlined, fontPackage: _package);
  static const musicOff = IconData(0xe440, fontFamily: _outlined, fontPackage: _package);
  static const networkWifi1Bar = IconData(0xebe4, fontFamily: _outlined, fontPackage: _package);
  static const networkWifi2Bar = IconData(0xebd6, fontFamily: _outlined, fontPackage: _package);
  static const networkWifi3Bar = IconData(0xebe1, fontFamily: _outlined, fontPackage: _package);
  static const notifications = IconData(0xe7f4, fontFamily: _outlined, fontPackage: _package);
  static const notificationsFilled = IconData(0xe7f4, fontFamily: _solid, fontPackage: _package);
  static const notificationsActive = IconData(0xe7f7, fontFamily: _outlined, fontPackage: _package);
  static const notificationsActiveFilled = IconData(0xe7f7, fontFamily: _solid, fontPackage: _package);
  static const notificationsOff = IconData(0xe7f6, fontFamily: _outlined, fontPackage: _package);
  static const notificationsOffFilled = IconData(0xe7f6, fontFamily: _solid, fontPackage: _package);
  static const openInFull = IconData(0xf1ce, fontFamily: _outlined, fontPackage: _package);
  static const openInNew = IconData(0xe895, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const openWith = IconData(0xe89f, fontFamily: _outlined, fontPackage: _package);
  static const palette = IconData(0xe3b7, fontFamily: _outlined, fontPackage: _package);
  static const paletteFilled = IconData(0xe3b7, fontFamily: _solid, fontPackage: _package);
  static const password = IconData(0xf042, fontFamily: _outlined, fontPackage: _package);
  static const pause = IconData(0xe034, fontFamily: _outlined, fontPackage: _package);
  static const pauseFilled = IconData(0xe034, fontFamily: _solid, fontPackage: _package);
  static const person = IconData(0xe7fd, fontFamily: _outlined, fontPackage: _package);
  static const personFilled = IconData(0xe7fd, fontFamily: _solid, fontPackage: _package);
  static const pin = IconData(0xf045, fontFamily: _outlined, fontPackage: _package);
  static const pinFilled = IconData(0xf045, fontFamily: _solid, fontPackage: _package);
  static const playArrow = IconData(0xe037, fontFamily: _outlined, fontPackage: _package);
  static const playArrowFilled = IconData(0xe037, fontFamily: _solid, fontPackage: _package);
  static const playCircle = IconData(0xe038, fontFamily: _outlined, fontPackage: _package);
  static const playCircleFilled = IconData(0xe038, fontFamily: _solid, fontPackage: _package);
  static const portableWifiOff = IconData(0xe0ce, fontFamily: _outlined, fontPackage: _package);
  static const powerSettingsNew = IconData(0xe8ac, fontFamily: _outlined, fontPackage: _package);
  static const public = IconData(0xe80b, fontFamily: _outlined, fontPackage: _package);
  static const pushPin = IconData(0xf10d, fontFamily: _outlined, fontPackage: _package);
  static const pushPinFilled = IconData(0xf10d, fontFamily: _solid, fontPackage: _package);
  static const radar = IconData(0xf04e, fontFamily: _outlined, fontPackage: _package);
  static const radioButtonChecked = IconData(0xe837, fontFamily: _outlined, fontPackage: _package);
  static const redo = IconData(0xe15a, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const refresh = IconData(0xe5d5, fontFamily: _outlined, fontPackage: _package);
  static const remove = IconData(0xe15b, fontFamily: _outlined, fontPackage: _package);
  static const removeCircle = IconData(0xe15c, fontFamily: _outlined, fontPackage: _package);
  static const removeCircleFilled = IconData(0xe15c, fontFamily: _solid, fontPackage: _package);
  static const restartAlt = IconData(0xf053, fontFamily: _outlined, fontPackage: _package);
  static const rocketLaunch = IconData(0xeb9b, fontFamily: _outlined, fontPackage: _package);
  static const rocketLaunchFilled = IconData(0xeb9b, fontFamily: _solid, fontPackage: _package);
  static const schedule = IconData(0xe192, fontFamily: _outlined, fontPackage: _package);
  static const scheduleFilled = IconData(0xe192, fontFamily: _solid, fontPackage: _package);
  static const screenRecord = IconData(0xf679, fontFamily: _outlined, fontPackage: _package);
  static const search = IconData(0xe8b6, fontFamily: _outlined, fontPackage: _package);
  static const searchOff = IconData(0xea76, fontFamily: _outlined, fontPackage: _package);
  static const security = IconData(0xe32a, fontFamily: _outlined, fontPackage: _package);
  static const selectAll = IconData(0xe162, fontFamily: _outlined, fontPackage: _package);
  static const send = IconData(0xe163, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const sendFilled = IconData(0xe163, fontFamily: _solid, fontPackage: _package, matchTextDirection: true);
  static const settings = IconData(0xe8b8, fontFamily: _outlined, fontPackage: _package);
  static const settingsFilled = IconData(0xe8b8, fontFamily: _solid, fontPackage: _package);
  static const shield = IconData(0xe75b, fontFamily: _outlined, fontPackage: _package);
  static const shieldFilled = IconData(0xe75b, fontFamily: _solid, fontPackage: _package);
  static const shift = IconData(0xe5f2, fontFamily: _outlined, fontPackage: _package);
  static const shiftFilled = IconData(0xe5f2, fontFamily: _solid, fontPackage: _package);
  static const shiftLock = IconData(0xf7ae, fontFamily: _outlined, fontPackage: _package);
  static const shiftLockFilled = IconData(0xf7ae, fontFamily: _solid, fontPackage: _package);
  static const signalCellularAlt = IconData(0xe202, fontFamily: _outlined, fontPackage: _package);
  static const signalCellularOff = IconData(0xe1d0, fontFamily: _outlined, fontPackage: _package);
  static const signalCellularOffFilled = IconData(0xe1d0, fontFamily: _solid, fontPackage: _package);
  static const signalWifi0Bar = IconData(0xf0b0, fontFamily: _outlined, fontPackage: _package);
  static const signalWifi4Bar = IconData(0xe1d8, fontFamily: _outlined, fontPackage: _package);
  static const simCard = IconData(0xe32b, fontFamily: _outlined, fontPackage: _package);
  static const simCardFilled = IconData(0xe32b, fontFamily: _solid, fontPackage: _package);
  static const skipNext = IconData(0xe044, fontFamily: _outlined, fontPackage: _package);
  static const skipNextFilled = IconData(0xe044, fontFamily: _solid, fontPackage: _package);
  static const skipPrevious = IconData(0xe045, fontFamily: _outlined, fontPackage: _package);
  static const skipPreviousFilled = IconData(0xe045, fontFamily: _solid, fontPackage: _package);
  static const spaceBar = IconData(0xe256, fontFamily: _outlined, fontPackage: _package);
  static const speaker = IconData(0xe32d, fontFamily: _outlined, fontPackage: _package);
  static const speakerFilled = IconData(0xe32d, fontFamily: _solid, fontPackage: _package);
  static const spellcheck = IconData(0xe8ce, fontFamily: _outlined, fontPackage: _package);
  static const speed = IconData(0xe9e4, fontFamily: _outlined, fontPackage: _package);
  static const speedFilled = IconData(0xe9e4, fontFamily: _solid, fontPackage: _package);
  static const sportsEsports = IconData(0xe6ec, fontFamily: _outlined, fontPackage: _package);
  static const sportsEsportsFilled = IconData(0xe6ec, fontFamily: _solid, fontPackage: _package);
  static const stop = IconData(0xe047, fontFamily: _outlined, fontPackage: _package);
  static const stopFilled = IconData(0xe047, fontFamily: _solid, fontPackage: _package);
  static const stopCircle = IconData(0xef71, fontFamily: _outlined, fontPackage: _package);
  static const stopCircleFilled = IconData(0xef71, fontFamily: _solid, fontPackage: _package);
  static const storage = IconData(0xe1db, fontFamily: _outlined, fontPackage: _package);
  static const swapHoriz = IconData(0xe8d4, fontFamily: _outlined, fontPackage: _package);
  static const swipeVertical = IconData(0xeb51, fontFamily: _outlined, fontPackage: _package);
  static const swipeVerticalFilled = IconData(0xeb51, fontFamily: _solid, fontPackage: _package);
  static const sync = IconData(0xe627, fontFamily: _outlined, fontPackage: _package);
  static const syncProblem = IconData(0xe629, fontFamily: _outlined, fontPackage: _package);
  static const syncProblemFilled = IconData(0xe629, fontFamily: _solid, fontPackage: _package);
  static const terminal = IconData(0xeb8e, fontFamily: _outlined, fontPackage: _package);
  static const textFields = IconData(0xe262, fontFamily: _outlined, fontPackage: _package);
  static const touchApp = IconData(0xe913, fontFamily: _outlined, fontPackage: _package);
  static const touchAppFilled = IconData(0xe913, fontFamily: _solid, fontPackage: _package);
  static const travelExplore = IconData(0xe2db, fontFamily: _outlined, fontPackage: _package);
  static const tune = IconData(0xe429, fontFamily: _outlined, fontPackage: _package);
  static const undo = IconData(0xe166, fontFamily: _outlined, fontPackage: _package, matchTextDirection: true);
  static const verified = IconData(0xe031, fontFamily: _outlined, fontPackage: _package);
  static const verifiedFilled = IconData(0xe031, fontFamily: _solid, fontPackage: _package);
  static const viewWeek = IconData(0xe8f3, fontFamily: _outlined, fontPackage: _package);
  static const viewWeekFilled = IconData(0xe8f3, fontFamily: _solid, fontPackage: _package);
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
  static const warning = IconData(0xe002, fontFamily: _outlined, fontPackage: _package);
  static const warningFilled = IconData(0xe002, fontFamily: _solid, fontPackage: _package);
  static const webAsset = IconData(0xe069, fontFamily: _outlined, fontPackage: _package);
  static const widgets = IconData(0xe1bd, fontFamily: _outlined, fontPackage: _package);
  static const widgetsFilled = IconData(0xe1bd, fontFamily: _solid, fontPackage: _package);
  static const wifi = IconData(0xe63e, fontFamily: _outlined, fontPackage: _package);
  static const wifiFind = IconData(0xeb31, fontFamily: _outlined, fontPackage: _package);
  static const wifiFindFilled = IconData(0xeb31, fontFamily: _solid, fontPackage: _package);
  static const wifiOff = IconData(0xe648, fontFamily: _outlined, fontPackage: _package);

  /// The filled drawing of each symbol that has one, by its code.
  static const Map<int, IconData> _filled = {
    0xe1fe: addToHomeScreenFilled,
    0xef3d: adminPanelSettingsFilled,
    0xe764: backHandFilled,
    0xe14a: backspaceFilled,
    0xf300: batteryAndroidShieldFilled,
    0xe1f9: bedtimeFilled,
    0xe033: blockFilled,
    0xea0b: boltFilled,
    0xe3ab: brightness6Filled,
    0xe1ab: brightnessAutoFilled,
    0xe3ad: brokenImageFilled,
    0xe0b0: callFilled,
    0xe3b4: centerFocusStrongFilled,
    0xef4a: circleFilled,
    0xe2c1: cloudOffFilled,
    0xe30a: computerFilled,
    0xe14d: contentCopyFilled,
    0xe51c: darkModeFilled,
    0xe99b: dashboardCustomizeFilled,
    0xe872: deleteFilled,
    0xe99d: desktopAccessDisabledFilled,
    0xe30c: desktopWindowsFilled,
    0xe30d: developerBoardFilled,
    0xe531: directionsCarFilled,
    0xe15c: doNotDisturbOnFilled,
    0xe30e: dockFilled,
    0xe06f: draftFilled,
    0xe24e: emojiEmotionsFilled,
    0xe71a: emojiEventsFilled,
    0xea1b: emojiFoodBeverageFilled,
    0xea1c: emojiNatureFilled,
    0xea24: emojiObjectsFilled,
    0xec1a: energySavingsLeafFilled,
    0xe000: errorFilled,
    0xe87b: extensionFilled,
    0xe153: flagFilled,
    0xf00b: flashlightOnFilled,
    0xe2c7: folderFilled,
    0xeb83: folderOffFilled,
    0xe021: gamepadFilled,
    0xe9b0: gridViewFilled,
    0xe310: headphonesFilled,
    0xe251: imageFilled,
    0xe43f: imageSearchFilled,
    0xe88e: infoFilled,
    0xe62a: installMobileFilled,
    0xe7c8: interestsFilled,
    0xe73c: keyFilled,
    0xe312: keyboardFilled,
    0xe518: lightModeFilled,
    0xe0c8: locationOnFilled,
    0xe88d: lockFilled,
    0xe898: lockOpenFilled,
    0xeb9d: markUnreadChatAltFilled,
    0xe322: memoryFilled,
    0xe029: micFilled,
    0xe02b: micOffFilled,
    0xe0d4: mobileFilled,
    0xe0db: mobileCancelFilled,
    0xe1c1: mobileRotateFilled,
    0xe1c0: mobileRotateLockFilled,
    0xe62d: mobileVibrateFilled,
    0xef5b: monitorFilled,
    0xe323: mouseFilled,
    0xe7f4: notificationsFilled,
    0xe7f7: notificationsActiveFilled,
    0xe7f6: notificationsOffFilled,
    0xe3b7: paletteFilled,
    0xe034: pauseFilled,
    0xe7fd: personFilled,
    0xf045: pinFilled,
    0xe037: playArrowFilled,
    0xe038: playCircleFilled,
    0xf10d: pushPinFilled,
    0xeb9b: rocketLaunchFilled,
    0xe192: scheduleFilled,
    0xe163: sendFilled,
    0xe8b8: settingsFilled,
    0xe75b: shieldFilled,
    0xe5f2: shiftFilled,
    0xf7ae: shiftLockFilled,
    0xe1d0: signalCellularOffFilled,
    0xe32b: simCardFilled,
    0xe044: skipNextFilled,
    0xe045: skipPreviousFilled,
    0xe32d: speakerFilled,
    0xe9e4: speedFilled,
    0xe6ec: sportsEsportsFilled,
    0xe047: stopFilled,
    0xef71: stopCircleFilled,
    0xeb51: swipeVerticalFilled,
    0xe629: syncProblemFilled,
    0xe913: touchAppFilled,
    0xe031: verifiedFilled,
    0xe8f3: viewWeekFilled,
    0xe417: visibilityFilled,
    0xe8f5: visibilityOffFilled,
    0xe04d: volumeDownFilled,
    0xe04f: volumeOffFilled,
    0xe050: volumeUpFilled,
    0xe002: warningFilled,
    0xe1bd: widgetsFilled,
    0xeb31: wifiFindFilled,
  };
}
