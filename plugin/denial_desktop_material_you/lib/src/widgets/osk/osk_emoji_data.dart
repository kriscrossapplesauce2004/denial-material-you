// Unicode's emoji. Their English names and aliases come from the Python package
// "emoji" (https://github.com/carpedm20/emoji), with some search words added.
// Its license:
//
// New BSD License
//
// Copyright (c) 2014-2026, Taehoon Kim, Kevin Wurster
// All rights reserved.
//
// Redistribution and use in source and binary forms, with or without
// modification, are permitted provided that the following conditions are met:
//
// * Redistributions of source code must retain the above copyright notice, this
//   list of conditions and the following disclaimer.
//
// * Redistributions in binary form must reproduce the above copyright notice,
//   this list of conditions and the following disclaimer in the documentation
//   and/or other materials provided with the distribution.
//
// * The names of its contributors may not be used to endorse or promote products
//   derived from this software without specific prior written permission.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
// AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
// IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
// DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
// FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
// DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
// SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
// CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
// OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
// OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

/// The emoji the keyboard offers, in Unicode's own order. Skin tones and
/// gendered variants of a neutral emoji are left out.
const Map<String, String> oskEmoji = {
  'smileys':
      '😀 😃 😄 😁 😆 😅 🤣 😂 🙂 🙃 🫠 😉 😊 😇 🥰 😍 '
      '🤩 😘 😗 ☺️ 😚 😙 🥲 😋 😛 😜 🤪 😝 🤑 🤗 🤭 🫢 '
      '🫣 🤫 🤔 🫡 🤐 🤨 😐 😑 😶 🫥 😶‍🌫️ 😏 😒 🙄 😬 😮‍💨 '
      '🤥 🫨 😌 😔 😪 🤤 😴 😷 🤒 🤕 🤢 🤮 🤧 🥵 🥶 🥴 '
      '😵 😵‍💫 🤯 🤠 🥳 🥸 😎 🤓 🧐 😕 🫤 😟 🙁 ☹️ 😮 😯 '
      '😲 😳 🥺 🥹 😦 😧 😨 😰 😥 😢 😭 😱 😖 😣 😞 😓 '
      '😩 😫 🥱 😤 😡 😠 🤬 😈 👿 💀 ☠️ 💩 🤡 👹 👺 👻 '
      '👽 👾 🤖 😺 😸 😹 😻 😼 😽 🙀 😿 😾 🙈 🙉 🙊 💌 '
      '💘 💝 💖 💗 💓 💞 💕 💟 ❣️ 💔 ❤️‍🔥 ❤️‍🩹 ❤️ 🩷 🧡 💛 '
      '💚 💙 🩵 💜 🤎 🖤 🩶 🤍 💋 💯 💢 💥 💫 💦 💨 🕳️ '
      '💬 👁️‍🗨️ 🗨️ 🗯️ 💭 💤',
  'people':
      '👋 🤚 🖐️ ✋ 🖖 🫱 🫲 🫳 🫴 🫷 🫸 👌 🤌 🤏 ✌️ 🤞 '
      '🫰 🤟 🤘 🤙 👈 👉 👆 🖕 👇 ☝️ 🫵 👍 👎 ✊ 👊 🤛 '
      '🤜 👏 🙌 🫶 👐 🤲 🤝 🙏 ✍️ 💅 🤳 💪 🦾 🦿 🦵 🦶 '
      '👂 🦻 👃 🧠 🫀 🫁 🦷 🦴 👀 👁️ 👅 👄 🫦 👶 🧒 👦 '
      '👧 🧑 👱 👨 🧔 👩 🧑‍🦰 🧑‍🦱 🧑‍🦳 🧑‍🦲 🧓 👴 👵 🙍 🙎 🙅 '
      '🙆 💁 🙋 🧏 🙇 🤦 🤷 🧑‍⚕️ 🧑‍🎓 🧑‍🏫 🧑‍⚖️ 🧑‍🌾 🧑‍🍳 🧑‍🔧 🧑‍🏭 🧑‍💼 '
      '🧑‍🔬 🧑‍💻 🧑‍🎤 🧑‍🎨 🧑‍✈️ 🧑‍🚀 🧑‍🚒 👮 🕵️ 💂 🥷 👷 🫅 🤴 👸 👳 '
      '👲 🧕 🤵 👰 🤰 🫃 🫄 🤱 🧑‍🍼 👼 🎅 🤶 🧑‍🎄 🦸 🦹 🧙 '
      '🧚 🧛 🧜 🧝 🧞 🧟 🧌 💆 💇 🚶 🧍 🧎 🧑‍🦯 🧑‍🦼 🧑‍🦽 🏃 '
      '💃 🕺 🕴️ 👯 🧖 🧗 🤺 🏇 ⛷️ 🏂 🏌️ 🏄 🚣 🏊 ⛹️ 🏋️ '
      '🚴 🚵 🤸 🤼 🤽 🤾 🤹 🧘 🛀 🛌 👭 👫 👬 💏 💑 🗣️ '
      '👤 👥 🫂 👪 👣',
  'nature':
      '🐵 🐒 🦍 🦧 🐶 🐕 🦮 🐕‍🦺 🐩 🐺 🦊 🦝 🐱 🐈 🐈‍⬛ 🦁 '
      '🐯 🐅 🐆 🐴 🫎 🫏 🐎 🦄 🦓 🦌 🦬 🐮 🐂 🐃 🐄 🐷 '
      '🐖 🐗 🐽 🐏 🐑 🐐 🐪 🐫 🦙 🦒 🐘 🦣 🦏 🦛 🐭 🐁 '
      '🐀 🐹 🐰 🐇 🐿️ 🦫 🦔 🦇 🐻 🐻‍❄️ 🐨 🐼 🦥 🦦 🦨 🦘 '
      '🦡 🐾 🦃 🐔 🐓 🐣 🐤 🐥 🐦 🐧 🕊️ 🦅 🦆 🦢 🦉 🦤 '
      '🪶 🦩 🦚 🦜 🪽 🐦‍⬛ 🪿 🐸 🐊 🐢 🦎 🐍 🐲 🐉 🦕 🦖 '
      '🐳 🐋 🐬 🦭 🐟 🐠 🐡 🦈 🐙 🐚 🪸 🪼 🦀 🦞 🦐 🦑 '
      '🦪 🐌 🦋 🐛 🐜 🐝 🪲 🐞 🦗 🪳 🕷️ 🕸️ 🦂 🦟 🪰 🪱 '
      '🦠 💐 🌸 💮 🪷 🏵️ 🌹 🥀 🌺 🌻 🌼 🌷 🪻 🌱 🪴 🌲 '
      '🌳 🌴 🌵 🌾 🌿 ☘️ 🍀 🍁 🍂 🍃 🪹 🪺 🍄',
  'food':
      '🍇 🍈 🍉 🍊 🍋 🍌 🍍 🥭 🍎 🍏 🍐 🍑 🍒 🍓 🫐 🥝 '
      '🍅 🫒 🥥 🥑 🍆 🥔 🥕 🌽 🌶️ 🫑 🥒 🥬 🥦 🧄 🧅 🥜 '
      '🫘 🌰 🫚 🫛 🍞 🥐 🥖 🫓 🥨 🥯 🥞 🧇 🧀 🍖 🍗 🥩 '
      '🥓 🍔 🍟 🍕 🌭 🥪 🌮 🌯 🫔 🥙 🧆 🥚 🍳 🥘 🍲 🫕 '
      '🥣 🥗 🍿 🧈 🧂 🥫 🍱 🍘 🍙 🍚 🍛 🍜 🍝 🍠 🍢 🍣 '
      '🍤 🍥 🥮 🍡 🥟 🥠 🥡 🍦 🍧 🍨 🍩 🍪 🎂 🍰 🧁 🥧 '
      '🍫 🍬 🍭 🍮 🍯 🍼 🥛 ☕ 🫖 🍵 🍶 🍾 🍷 🍸 🍹 🍺 '
      '🍻 🥂 🥃 🫗 🥤 🧋 🧃 🧉 🧊 🥢 🍽️ 🍴 🥄 🔪 🫙 🏺',
  'travel':
      '🌍 🌎 🌏 🌐 🗺️ 🗾 🧭 🏔️ ⛰️ 🌋 🗻 🏕️ 🏖️ 🏜️ 🏝️ 🏞️ '
      '🏟️ 🏛️ 🏗️ 🧱 🪨 🪵 🛖 🏘️ 🏚️ 🏠 🏡 🏢 🏣 🏤 🏥 🏦 '
      '🏨 🏩 🏪 🏫 🏬 🏭 🏯 🏰 💒 🗼 🗽 ⛪ 🕌 🛕 🕍 ⛩️ '
      '🕋 ⛲ ⛺ 🌁 🌃 🏙️ 🌄 🌅 🌆 🌇 🌉 ♨️ 🎠 🛝 🎡 🎢 '
      '💈 🎪 🚂 🚃 🚄 🚅 🚆 🚇 🚈 🚉 🚊 🚝 🚞 🚋 🚌 🚍 '
      '🚎 🚐 🚑 🚒 🚓 🚔 🚕 🚖 🚗 🚘 🚙 🛻 🚚 🚛 🚜 🏎️ '
      '🏍️ 🛵 🦽 🦼 🛺 🚲 🛴 🛹 🛼 🚏 🛣️ 🛤️ 🛢️ ⛽ 🛞 🚨 '
      '🚥 🚦 🛑 🚧 ⚓ 🛟 ⛵ 🛶 🚤 🛳️ ⛴️ 🛥️ 🚢 ✈️ 🛩️ 🛫 '
      '🛬 🪂 💺 🚁 🚟 🚠 🚡 🛰️ 🚀 🛸 🛎️ 🧳 ⌛ ⏳ ⌚ ⏰ '
      '⏱️ ⏲️ 🕰️ 🕛 🕧 🕐 🕜 🕑 🕝 🕒 🕞 🕓 🕟 🕔 🕠 🕕 '
      '🕡 🕖 🕢 🕗 🕣 🕘 🕤 🕙 🕥 🕚 🕦 🌑 🌒 🌓 🌔 🌕 '
      '🌖 🌗 🌘 🌙 🌚 🌛 🌜 🌡️ ☀️ 🌝 🌞 🪐 ⭐ 🌟 🌠 🌌 '
      '☁️ ⛅ ⛈️ 🌤️ 🌥️ 🌦️ 🌧️ 🌨️ 🌩️ 🌪️ 🌫️ 🌬️ 🌀 🌈 🌂 ☂️ '
      '☔ ⛱️ ⚡ ❄️ ☃️ ⛄ ☄️ 🔥 💧 🌊',
  'activities':
      '🎃 🎄 🎆 🎇 🧨 ✨ 🎈 🎉 🎊 🎋 🎍 🎎 🎏 🎐 🎑 🧧 '
      '🎀 🎁 🎗️ 🎟️ 🎫 🎖️ 🏆 🏅 🥇 🥈 🥉 ⚽ ⚾ 🥎 🏀 🏐 '
      '🏈 🏉 🎾 🥏 🎳 🏏 🏑 🏒 🥍 🏓 🏸 🥊 🥋 🥅 ⛳ ⛸️ '
      '🎣 🤿 🎽 🎿 🛷 🥌 🎯 🪀 🪁 🔫 🎱 🔮 🪄 🎮 🕹️ 🎰 '
      '🎲 🧩 🧸 🪅 🪩 🪆 ♠️ ♥️ ♦️ ♣️ ♟️ 🃏 🀄 🎴 🎭 🖼️ '
      '🎨 🧵 🪡 🧶 🪢',
  'objects':
      '👓 🕶️ 🥽 🥼 🦺 👔 👕 👖 🧣 🧤 🧥 🧦 👗 👘 🥻 🩱 '
      '🩲 🩳 👙 👚 🪭 👛 👜 👝 🛍️ 🎒 🩴 👞 👟 🥾 🥿 👠 '
      '👡 🩰 👢 🪮 👑 👒 🎩 🎓 🧢 🪖 ⛑️ 📿 💄 💍 💎 🔇 '
      '🔈 🔉 🔊 📢 📣 📯 🔔 🔕 🎼 🎵 🎶 🎙️ 🎚️ 🎛️ 🎤 🎧 '
      '📻 🎷 🪗 🎸 🎹 🎺 🎻 🪕 🥁 🪘 🪇 🪈 📱 📲 ☎️ 📞 '
      '📟 📠 🔋 🪫 🔌 💻 🖥️ 🖨️ ⌨️ 🖱️ 🖲️ 💽 💾 💿 📀 🧮 '
      '🎥 🎞️ 📽️ 🎬 📺 📷 📸 📹 📼 🔍 🔎 🕯️ 💡 🔦 🏮 🪔 '
      '📔 📕 📖 📗 📘 📙 📚 📓 📒 📃 📜 📄 📰 🗞️ 📑 🔖 '
      '🏷️ 💰 🪙 💴 💵 💶 💷 💸 💳 🧾 💹 ✉️ 📧 📨 📩 📤 '
      '📥 📦 📫 📪 📬 📭 📮 🗳️ ✏️ ✒️ 🖋️ 🖊️ 🖌️ 🖍️ 📝 💼 '
      '📁 📂 🗂️ 📅 📆 🗒️ 🗓️ 📇 📈 📉 📊 📋 📌 📍 📎 🖇️ '
      '📏 📐 ✂️ 🗃️ 🗄️ 🗑️ 🔒 🔓 🔏 🔐 🔑 🗝️ 🔨 🪓 ⛏️ ⚒️ '
      '🛠️ 🗡️ ⚔️ 💣 🪃 🏹 🛡️ 🪚 🔧 🪛 🔩 ⚙️ 🗜️ ⚖️ 🦯 🔗 '
      '⛓️ 🪝 🧰 🧲 🪜 ⚗️ 🧪 🧫 🧬 🔬 🔭 📡 💉 🩸 💊 🩹 '
      '🩼 🩺 🩻 🚪 🛗 🪞 🪟 🛏️ 🛋️ 🪑 🚽 🪠 🚿 🛁 🪤 🪒 '
      '🧴 🧷 🧹 🧺 🧻 🪣 🧼 🫧 🪥 🧽 🧯 🛒 🚬 ⚰️ 🪦 ⚱️ '
      '🧿 🪬 🗿 🪧 🪪',
  'symbols':
      '🏧 🚮 🚰 ♿ 🚹 🚺 🚻 🚼 🚾 🛂 🛃 🛄 🛅 ⚠️ 🚸 ⛔ '
      '🚫 🚳 🚭 🚯 🚱 🚷 📵 🔞 ☢️ ☣️ ⬆️ ↗️ ➡️ ↘️ ⬇️ ↙️ '
      '⬅️ ↖️ ↕️ ↔️ ↩️ ↪️ ⤴️ ⤵️ 🔃 🔄 🔙 🔚 🔛 🔜 🔝 🛐 '
      '⚛️ 🕉️ ✡️ ☸️ ☯️ ✝️ ☦️ ☪️ ☮️ 🕎 🔯 🪯 ♈ ♉ ♊ ♋ '
      '♌ ♍ ♎ ♏ ♐ ♑ ♒ ♓ ⛎ 🔀 🔁 🔂 ▶️ ⏩ ⏭️ ⏯️ '
      '◀️ ⏪ ⏮️ 🔼 ⏫ 🔽 ⏬ ⏸️ ⏹️ ⏺️ ⏏️ 🎦 🔅 🔆 📶 🛜 '
      '📳 📴 ♀️ ♂️ ⚧️ ✖️ ➕ ➖ ➗ 🟰 ♾️ ‼️ ⁉️ ❓ ❔ ❕ '
      '❗ 〰️ 💱 💲 ⚕️ ♻️ ⚜️ 🔱 📛 🔰 ⭕ ✅ ☑️ ✔️ ❌ ❎ '
      '➰ ➿ 〽️ ✳️ ✴️ ❇️ ©️ ®️ ™️ #️⃣ *️⃣ 0️⃣ 1️⃣ 2️⃣ 3️⃣ 4️⃣ '
      '5️⃣ 6️⃣ 7️⃣ 8️⃣ 9️⃣ 🔟 🔠 🔡 🔢 🔣 🔤 🅰️ 🆎 🅱️ 🆑 🆒 '
      '🆓 ℹ️ 🆔 Ⓜ️ 🆕 🆖 🅾️ 🆗 🅿️ 🆘 🆙 🆚 🈁 🈂️ 🈷️ 🈶 '
      '🈯 🉐 🈹 🈚 🈲 🉑 🈸 🈴 🈳 ㊗️ ㊙️ 🈺 🈵 🔴 🟠 🟡 '
      '🟢 🔵 🟣 🟤 ⚫ ⚪ 🟥 🟧 🟨 🟩 🟦 🟪 🟫 ⬛ ⬜ ◼️ '
      '◻️ ◾ ◽ ▪️ ▫️ 🔶 🔷 🔸 🔹 🔺 🔻 💠 🔘 🔳 🔲',
  'flags':
      '🏁 🚩 🎌 🏴 🏳️ 🏳️‍🌈 🏳️‍⚧️ 🏴‍☠️ 🇦🇨 🇦🇩 🇦🇪 🇦🇫 🇦🇬 🇦🇮 🇦🇱 🇦🇲 '
      '🇦🇴 🇦🇶 🇦🇷 🇦🇸 🇦🇹 🇦🇺 🇦🇼 🇦🇽 🇦🇿 🇧🇦 🇧🇧 🇧🇩 🇧🇪 🇧🇫 🇧🇬 🇧🇭 '
      '🇧🇮 🇧🇯 🇧🇱 🇧🇲 🇧🇳 🇧🇴 🇧🇶 🇧🇷 🇧🇸 🇧🇹 🇧🇻 🇧🇼 🇧🇾 🇧🇿 🇨🇦 🇨🇨 '
      '🇨🇩 🇨🇫 🇨🇬 🇨🇭 🇨🇮 🇨🇰 🇨🇱 🇨🇲 🇨🇳 🇨🇴 🇨🇵 🇨🇷 🇨🇺 🇨🇻 🇨🇼 🇨🇽 '
      '🇨🇾 🇨🇿 🇩🇪 🇩🇬 🇩🇯 🇩🇰 🇩🇲 🇩🇴 🇩🇿 🇪🇦 🇪🇨 🇪🇪 🇪🇬 🇪🇭 🇪🇷 🇪🇸 '
      '🇪🇹 🇪🇺 🇫🇮 🇫🇯 🇫🇰 🇫🇲 🇫🇴 🇫🇷 🇬🇦 🇬🇧 🇬🇩 🇬🇪 🇬🇫 🇬🇬 🇬🇭 🇬🇮 '
      '🇬🇱 🇬🇲 🇬🇳 🇬🇵 🇬🇶 🇬🇷 🇬🇸 🇬🇹 🇬🇺 🇬🇼 🇬🇾 🇭🇰 🇭🇲 🇭🇳 🇭🇷 🇭🇹 '
      '🇭🇺 🇮🇨 🇮🇩 🇮🇪 🇮🇱 🇮🇲 🇮🇳 🇮🇴 🇮🇶 🇮🇷 🇮🇸 🇮🇹 🇯🇪 🇯🇲 🇯🇴 🇯🇵 '
      '🇰🇪 🇰🇬 🇰🇭 🇰🇮 🇰🇲 🇰🇳 🇰🇵 🇰🇷 🇰🇼 🇰🇾 🇰🇿 🇱🇦 🇱🇧 🇱🇨 🇱🇮 🇱🇰 '
      '🇱🇷 🇱🇸 🇱🇹 🇱🇺 🇱🇻 🇱🇾 🇲🇦 🇲🇨 🇲🇩 🇲🇪 🇲🇫 🇲🇬 🇲🇭 🇲🇰 🇲🇱 🇲🇲 '
      '🇲🇳 🇲🇴 🇲🇵 🇲🇶 🇲🇷 🇲🇸 🇲🇹 🇲🇺 🇲🇻 🇲🇼 🇲🇽 🇲🇾 🇲🇿 🇳🇦 🇳🇨 🇳🇪 '
      '🇳🇫 🇳🇬 🇳🇮 🇳🇱 🇳🇴 🇳🇵 🇳🇷 🇳🇺 🇳🇿 🇴🇲 🇵🇦 🇵🇪 🇵🇫 🇵🇬 🇵🇭 🇵🇰 '
      '🇵🇱 🇵🇲 🇵🇳 🇵🇷 🇵🇸 🇵🇹 🇵🇼 🇵🇾 🇶🇦 🇷🇪 🇷🇴 🇷🇸 🇷🇺 🇷🇼 🇸🇦 🇸🇧 '
      '🇸🇨 🇸🇩 🇸🇪 🇸🇬 🇸🇭 🇸🇮 🇸🇯 🇸🇰 🇸🇱 🇸🇲 🇸🇳 🇸🇴 🇸🇷 🇸🇸 🇸🇹 🇸🇻 '
      '🇸🇽 🇸🇾 🇸🇿 🇹🇦 🇹🇨 🇹🇩 🇹🇫 🇹🇬 🇹🇭 🇹🇯 🇹🇰 🇹🇱 🇹🇲 🇹🇳 🇹🇴 🇹🇷 '
      '🇹🇹 🇹🇻 🇹🇼 🇹🇿 🇺🇦 🇺🇬 🇺🇲 🇺🇳 🇺🇸 🇺🇾 🇺🇿 🇻🇦 🇻🇨 🇻🇪 🇻🇬 🇻🇮 '
      '🇻🇳 🇻🇺 🇼🇫 🇼🇸 🇽🇰 🇾🇪 🇾🇹 🇿🇦 🇿🇲 🇿🇼 🏴󠁧󠁢󠁥󠁮󠁧󠁿 🏴󠁧󠁢󠁳󠁣󠁴󠁿 🏴󠁧󠁢󠁷󠁬󠁳󠁿',
};

/// Each emoji and the words that find it, one to a line.
const String oskEmojiWords = '''
😀 grinning
😃 grinning big eyes smiley
😄 grinning smiling eyes smile happy
😁 beaming smiling eyes grin
😆 grinning squinting satisfied laughing
😅 grinning sweat smile phew
🤣 rolling on floor laughing rofl lol haha laugh
😂 tears joy lol haha laugh cry
🙂 slightly smiling
🙃 upside down
🫠 melting
😉 winking wink
😊 smiling eyes blush happy smile
😇 smiling halo innocent
🥰 smiling hearts three love
😍 smiling heart eyes love
🤩 star struck
😘 blowing a kiss kissing heart love
😗 kissing
☺️ smiling relaxed
😚 kissing closed eyes
😙 kissing smiling eyes
🥲 smiling tear
😋 savoring food yum
😛 tongue stuck out
😜 winking tongue stuck out eye
🤪 zany
😝 squinting tongue stuck out closed eyes
🤑 money mouth
🤗 smiling open hands hugging hugs
🤭 hand over mouth
🫢 open eyes hand over mouth
🫣 peeking eye
🤫 shushing
🤔 thinking hmm
🫡 saluting
🤐 zipper mouth
🤨 raised eyebrow
😐 neutral
😑 expressionless
😶 without mouth no
🫥 dotted line
😶‍🌫️ in clouds
😏 smirking smirk
😒 unamused
🙄 rolling eyes roll whatever
😬 grimacing awkward
😮‍💨 exhaling
🤥 lying
🫨 shaking
😌 relieved
😔 pensive
😪 sleepy
🤤 drooling
😴 sleeping tired sleep
😷 medical mask
🤒 thermometer sick
🤕 head bandage
🤢 nauseated sick
🤮 vomiting sick vomit
🤧 sneezing
🥵 hot
🥶 cold
🥴 woozy
😵 crossed out eyes dizzy knocked
😵‍💫 spiral eyes
🤯 exploding head
🤠 cowboy hat
🥳 partying birthday celebrate
🥸 disguised
😎 smiling sunglasses cool
🤓 nerd
🧐 monocle
😕 confused
🫤 diagonal mouth
😟 worried
🙁 slightly frowning sad
☹️ frowning white
😮 open mouth
😯 hushed
😲 astonished
😳 flushed
🥺 pleading
🥹 holding back tears
😦 frowning open mouth
😧 anguished
😨 fearful
😰 anxious sweat cold
😥 sad but relieved disappointed
😢 crying cry sad
😭 loudly crying sob sad cry
😱 screaming in fear scream omg scared
😖 confounded
😣 persevering persevere
😞 disappointed sad
😓 downcast sweat
😩 weary
😫 tired
🥱 yawning tired bored
😤 steam from nose triumph
😡 enraged rage pout angry mad
😠 angry
🤬 symbols on mouth cursing
😈 smiling horns imp
👿 angry horns imp
💀 skull dead lol
☠️ skull crossbones
💩 pile poo poop hankey shit
🤡 clown
👹 ogre japanese
👺 goblin japanese
👻 ghost
👽 alien
👾 alien monster space invader
🤖 robot
😺 grinning cat smiley
😸 grinning cat smiling eyes smile
😹 cat tears joy
😻 smiling cat heart eyes
😼 cat wry smile smirk
😽 kissing cat
🙀 weary cat scream
😿 crying cat
😾 pouting cat
🙈 see no evil monkey
🙉 hear no evil monkey
🙊 speak no evil monkey
💌 love letter
💘 heart arrow cupid
💝 heart ribbon gift
💖 sparkling heart
💗 growing heart heartpulse
💓 beating heart heartbeat
💞 revolving hearts
💕 two hearts
💟 heart decoration
❣️ heart exclamation heavy mark ornament
💔 broken heart
❤️‍🔥 heart on fire
❤️‍🩹 mending heart
❤️ red heart love
🩷 pink heart
🧡 orange heart
💛 yellow heart
💚 green heart
💙 blue heart
🩵 light blue heart
💜 purple heart
🤎 brown heart
🖤 black heart
🩶 grey heart
🤍 white heart
💋 kiss mark
💯 hundred points 100 perfect
💢 anger symbol
💥 collision boom
💫 dizzy
💦 sweat droplets drops
💨 dashing away dash
🕳️ hole
💬 speech balloon
👁️‍🗨️ eye in speech bubble
🗨️ left speech bubble
🗯️ right anger bubble
💭 thought balloon
💤 zzz
👋 waving hand wave hi hello bye
🤚 raised back hand
🖐️ hand fingers splayed raised
✋ raised hand
🖖 vulcan salute raised hand part between middle ring fingers
🫱 rightwards hand
🫲 leftwards hand
🫳 palm down hand
🫴 palm up hand
🫷 leftwards pushing hand
🫸 rightwards pushing hand
👌 ok hand
🤌 pinched fingers
🤏 pinching hand
✌️ victory hand v
🤞 crossed fingers
🫰 hand index finger thumb crossed
🤟 love you gesture
🤘 sign horns metal
🤙 call me hand
👈 backhand index pointing left point
👉 backhand index pointing right point
👆 backhand index pointing up point 2
🖕 middle finger fu reversed hand extended
👇 backhand index pointing down point
☝️ index pointing up point
🫵 index pointing at viewer
👍 thumbs up thumbsup +1 yes ok good like
👎 thumbs down thumbsdown 1 no bad dislike
✊ raised fist
👊 oncoming fist punch facepunch
🤛 left facing fist
🤜 right facing fist
👏 clapping hands clap
🙌 raising hands raised yay
🫶 heart hands
👐 open hands
🤲 palms up together
🤝 handshake
🙏 folded hands pray please thanks
✍️ writing hand
💅 nail polish care
🤳 selfie
💪 flexed biceps muscle strong gym
🦾 mechanical arm
🦿 mechanical leg
🦵 leg
🦶 foot
👂 ear
🦻 ear hearing aid
👃 nose
🧠 brain
🫀 anatomical heart
🫁 lungs
🦷 tooth
🦴 bone
👀 eyes look see
👁️ eye
👅 tongue
👄 mouth lips
🫦 biting lip
👶 baby
🧒 child
👦 boy
👧 girl
🧑 person adult
👱 person blond hair haired
👨 man
🧔 person beard bearded
👩 woman
🧑‍🦰 person red hair
🧑‍🦱 person curly hair
🧑‍🦳 person white hair
🧑‍🦲 person bald
🧓 older person adult
👴 old man older
👵 old woman older
🙍 person frowning
🙎 person pouting
🙅 person gesturing no good
🙆 person gesturing ok
💁 person tipping hand information desk
🙋 person raising hand
🧏 deaf person
🙇 person bowing bow
🤦 person facepalming facepalm fail
🤷 person shrugging shrug dunno whatever
🧑‍⚕️ health worker
🧑‍🎓 student
🧑‍🏫 teacher
🧑‍⚖️ judge
🧑‍🌾 farmer
🧑‍🍳 cook
🧑‍🔧 mechanic
🧑‍🏭 factory worker
🧑‍💼 office worker
🧑‍🔬 scientist
🧑‍💻 technologist
🧑‍🎤 singer
🧑‍🎨 artist
🧑‍✈️ pilot
🧑‍🚀 astronaut
🧑‍🚒 firefighter
👮 police officer cop
🕵️ detective sleuth or spy
💂 guard
🥷 ninja
👷 construction worker
🫅 person crown
🤴 prince
👸 princess
👳 person wearing turban
👲 person skullcap man gua pi mao
🧕 woman headscarf
🤵 person in tuxedo
👰 person veil
🤰 pregnant woman
🫃 pregnant man
🫄 pregnant person
🤱 breast feeding
🧑‍🍼 person feeding baby
👼 baby angel
🎅 santa claus
🤶 mrs claus
🧑‍🎄 mx claus
🦸 superhero
🦹 supervillain
🧙 mage
🧚 fairy
🧛 vampire
🧜 merperson
🧝 elf
🧞 genie
🧟 zombie
🧌 troll
💆 person getting massage
💇 person getting haircut
🚶 person walking
🧍 person standing
🧎 person kneeling
🧑‍🦯 person white cane probing
🧑‍🦼 person in motorized wheelchair
🧑‍🦽 person in manual wheelchair
🏃 person running runner
💃 woman dancing dancer
🕺 man dancing
🕴️ person in suit levitating business man
👯 people bunny ears dancers
🧖 person in steamy room sauna
🧗 person climbing
🤺 person fencing
🏇 horse racing
⛷️ skier
🏂 snowboarder
🏌️ person golfing golfer
🏄 person surfing surfer
🚣 person rowing boat rowboat
🏊 person swimming swimmer
⛹️ person bouncing ball
🏋️ person lifting weights weight lifter
🚴 person biking bicyclist
🚵 person mountain biking bicyclist
🤸 person cartwheeling
🤼 people wrestling
🤽 person playing water polo
🤾 person playing handball
🤹 person juggling
🧘 person in lotus position
🛀 person taking bath
🛌 person in bed sleeping accommodation
👭 women holding hands two
👫 woman man holding hands couple
👬 men holding hands two
💏 kiss couplekiss
💑 couple heart
🗣️ speaking head in silhouette
👤 bust in silhouette
👥 busts in silhouette
🫂 people hugging
👪 family
👣 footprints
🐵 monkey
🐒 monkey
🦍 gorilla harambe
🦧 orangutan
🐶 dog
🐕 dog dog2
🦮 guide dog
🐕‍🦺 service dog
🐩 poodle
🐺 wolf
🦊 fox
🦝 raccoon
🐱 cat
🐈 cat cat2
🐈‍⬛ black cat
🦁 lion
🐯 tiger
🐅 tiger tiger2
🐆 leopard
🐴 horse
🫎 moose
🫏 donkey
🐎 horse racehorse
🦄 unicorn
🦓 zebra
🦌 deer
🦬 bison
🐮 cow
🐂 ox
🐃 water buffalo
🐄 cow cow2
🐷 pig
🐖 pig pig2
🐗 boar
🐽 pig nose
🐏 ram
🐑 ewe sheep
🐐 goat
🐪 camel dromedary
🐫 two hump camel
🦙 llama
🦒 giraffe
🐘 elephant
🦣 mammoth
🦏 rhinoceros
🦛 hippopotamus
🐭 mouse
🐁 mouse mouse2
🐀 rat
🐹 hamster
🐰 rabbit
🐇 rabbit rabbit2
🐿️ chipmunk
🦫 beaver
🦔 hedgehog
🦇 bat
🐻 bear
🐻‍❄️ polar bear
🐨 koala
🐼 panda
🦥 sloth
🦦 otter
🦨 skunk
🦘 kangaroo
🦡 badger
🐾 paw prints feet
🦃 turkey
🐔 chicken
🐓 rooster
🐣 hatching chick
🐤 baby chick
🐥 front facing baby chick hatched
🐦 bird
🐧 penguin
🕊️ dove peace
🦅 eagle
🦆 duck
🦢 swan
🦉 owl
🦤 dodo
🪶 feather
🦩 flamingo
🦚 peacock
🦜 parrot
🪽 wing
🐦‍⬛ black bird raven crow rook
🪿 goose
🐸 frog
🐊 crocodile
🐢 turtle
🦎 lizard
🐍 snake
🐲 dragon
🐉 dragon
🦕 sauropod
🦖 t rex
🐳 spouting whale
🐋 whale whale2
🐬 dolphin flipper
🦭 seal
🐟 fish
🐠 tropical fish
🐡 blowfish
🦈 shark
🐙 octopus
🐚 spiral shell
🪸 coral
🪼 jellyfish
🦀 crab
🦞 lobster
🦐 shrimp
🦑 squid
🦪 oyster
🐌 snail
🦋 butterfly
🐛 bug
🐜 ant
🐝 honeybee bee
🪲 beetle
🐞 lady beetle
🦗 cricket
🪳 cockroach
🕷️ spider
🕸️ spider web
🦂 scorpion
🦟 mosquito
🪰 fly
🪱 worm
🦠 microbe
💐 bouquet
🌸 cherry blossom
💮 white flower
🪷 lotus
🏵️ rosette
🌹 rose
🥀 wilted flower
🌺 hibiscus
🌻 sunflower
🌼 blossom
🌷 tulip
🪻 hyacinth
🌱 seedling
🪴 potted plant
🌲 evergreen tree
🌳 deciduous tree
🌴 palm tree
🌵 cactus
🌾 sheaf rice ear
🌿 herb
☘️ shamrock
🍀 four leaf clover
🍁 maple leaf
🍂 fallen leaf
🍃 leaf fluttering in wind leaves
🪹 empty nest
🪺 nest eggs
🍄 mushroom
🍇 grapes
🍈 melon
🍉 watermelon
🍊 tangerine orange mandarin
🍋 lemon
🍌 banana
🍍 pineapple
🥭 mango
🍎 red apple
🍏 green apple
🍐 pear
🍑 peach
🍒 cherries
🍓 strawberry
🫐 blueberries
🥝 kiwi fruit
🍅 tomato
🫒 olive
🥥 coconut
🥑 avocado
🍆 eggplant
🥔 potato
🥕 carrot
🌽 ear corn
🌶️ hot pepper
🫑 bell pepper
🥒 cucumber
🥬 leafy green
🥦 broccoli
🧄 garlic
🧅 onion
🥜 peanuts
🫘 beans
🌰 chestnut
🫚 ginger root
🫛 pea pod
🍞 bread
🥐 croissant
🥖 baguette bread
🫓 flatbread
🥨 pretzel
🥯 bagel
🥞 pancakes
🧇 waffle
🧀 cheese wedge
🍖 meat on bone
🍗 poultry leg
🥩 cut meat
🥓 bacon
🍔 hamburger
🍟 french fries
🍕 pizza
🌭 hot dog hotdog
🥪 sandwich
🌮 taco
🌯 burrito
🫔 tamale
🥙 stuffed flatbread
🧆 falafel
🥚 egg egg2
🍳 cooking egg fried
🥘 shallow pan food
🍲 pot food stew
🫕 fondue
🥣 bowl spoon
🥗 green salad
🍿 popcorn
🧈 butter
🧂 salt
🥫 canned food
🍱 bento box
🍘 rice cracker
🍙 rice ball
🍚 cooked rice
🍛 curry rice
🍜 steaming bowl ramen
🍝 spaghetti
🍠 roasted sweet potato
🍢 oden
🍣 sushi
🍤 fried shrimp
🍥 fish cake swirl
🥮 moon cake
🍡 dango
🥟 dumpling
🥠 fortune cookie
🥡 takeout box
🍦 soft ice cream icecream
🍧 shaved ice
🍨 ice cream
🍩 doughnut
🍪 cookie
🎂 birthday cake
🍰 shortcake cake
🧁 cupcake
🥧 pie
🍫 chocolate bar
🍬 candy
🍭 lollipop
🍮 custard
🍯 honey pot
🍼 baby bottle
🥛 glass milk
☕ hot beverage coffee tea drink
🫖 teapot
🍵 teacup without handle tea
🍶 sake
🍾 bottle popping cork champagne
🍷 wine glass
🍸 cocktail glass
🍹 tropical drink
🍺 beer mug drink
🍻 clinking beer mugs beers
🥂 clinking glasses
🥃 tumbler glass
🫗 pouring liquid
🥤 cup straw
🧋 bubble tea
🧃 beverage box
🧉 mate
🧊 ice cube
🥢 chopsticks
🍽️ fork knife plate cutlery
🍴 fork knife
🥄 spoon
🔪 kitchen knife hocho
🫙 jar
🏺 amphora
🌍 globe showing europe africa earth
🌎 globe showing americas earth
🌏 globe showing asia australia earth
🌐 globe meridians
🗺️ world map
🗾 map japan
🧭 compass
🏔️ snow capped mountain
⛰️ mountain
🌋 volcano
🗻 mount fuji
🏕️ camping
🏖️ beach umbrella
🏜️ desert
🏝️ desert island
🏞️ national park
🏟️ stadium
🏛️ classical building
🏗️ building construction
🧱 brick bricks
🪨 rock
🪵 wood
🛖 hut
🏘️ houses house buildings
🏚️ derelict house building
🏠 house home
🏡 house garden
🏢 office building
🏣 japanese post office
🏤 post office european
🏥 hospital
🏦 bank
🏨 hotel
🏩 love hotel
🏪 convenience store
🏫 school
🏬 department store
🏭 factory
🏯 japanese castle
🏰 castle european
💒 wedding
🗼 tokyo tower
🗽 statue liberty
⛪ church
🕌 mosque
🛕 hindu temple
🕍 synagogue
⛩️ shinto shrine
🕋 kaaba
⛲ fountain
⛺ tent
🌁 foggy
🌃 night stars
🏙️ cityscape
🌄 sunrise over mountains
🌅 sunrise
🌆 cityscape at dusk city sunset
🌇 sunset city sunrise
🌉 bridge at night
♨️ hot springs hotsprings
🎠 carousel horse
🛝 playground slide
🎡 ferris wheel
🎢 roller coaster
💈 barber pole
🎪 circus tent
🚂 locomotive steam
🚃 railway car
🚄 high speed train bullettrain side
🚅 bullet train bullettrain front
🚆 train train2
🚇 metro
🚈 light rail
🚉 station
🚊 tram
🚝 monorail
🚞 mountain railway
🚋 tram car train
🚌 bus
🚍 oncoming bus
🚎 trolleybus
🚐 minibus
🚑 ambulance
🚒 fire engine
🚓 police car
🚔 oncoming police car
🚕 taxi
🚖 oncoming taxi
🚗 automobile car red drive
🚘 oncoming automobile
🚙 sport utility vehicle blue car
🛻 pickup truck
🚚 delivery truck
🚛 articulated lorry
🚜 tractor
🏎️ racing car
🏍️ motorcycle racing
🛵 motor scooter
🦽 manual wheelchair
🦼 motorized wheelchair
🛺 auto rickshaw
🚲 bicycle bike
🛴 kick scooter
🛹 skateboard
🛼 roller skate
🚏 bus stop busstop
🛣️ motorway
🛤️ railway track
🛢️ oil drum
⛽ fuel pump fuelpump
🛞 wheel
🚨 police car light rotating
🚥 horizontal traffic light
🚦 vertical traffic light
🛑 stop sign
🚧 construction
⚓ anchor
🛟 ring buoy
⛵ sailboat boat
🛶 canoe
🚤 speedboat
🛳️ passenger ship
⛴️ ferry
🛥️ motor boat
🚢 ship
✈️ airplane travel flight
🛩️ small airplane
🛫 airplane departure flight
🛬 airplane arrival arriving flight
🪂 parachute
💺 seat
🚁 helicopter
🚟 suspension railway
🚠 mountain cableway
🚡 aerial tramway
🛰️ satellite artificial
🚀 rocket
🛸 flying saucer
🛎️ bellhop bell
🧳 luggage
⌛ hourglass done
⏳ hourglass not done flowing sand
⌚ watch
⏰ alarm clock time
⏱️ stopwatch
⏲️ timer clock
🕰️ mantelpiece clock
🕛 twelve oclock clock12
🕧 twelve thirty clock1230
🕐 one oclock clock1
🕜 one thirty clock130
🕑 two oclock clock2
🕝 two thirty clock230
🕒 three oclock clock3
🕞 three thirty clock330
🕓 four oclock clock4
🕟 four thirty clock430
🕔 five oclock clock5
🕠 five thirty clock530
🕕 six oclock clock6
🕡 six thirty clock630
🕖 seven oclock clock7
🕢 seven thirty clock730
🕗 eight oclock clock8
🕣 eight thirty clock830
🕘 nine oclock clock9
🕤 nine thirty clock930
🕙 ten oclock clock10
🕥 ten thirty clock1030
🕚 eleven oclock clock11
🕦 eleven thirty clock1130
🌑 new moon
🌒 waxing crescent moon
🌓 first quarter moon
🌔 waxing gibbous moon
🌕 full moon
🌖 waning gibbous moon
🌗 last quarter moon
🌘 waning crescent moon
🌙 crescent moon
🌚 new moon
🌛 first quarter moon
🌜 last quarter moon
🌡️ thermometer
☀️ sun sunny weather
🌝 full moon
🌞 sun
🪐 ringed planet
⭐ star
🌟 glowing star star2
🌠 shooting star stars
🌌 milky way
☁️ cloud
⛅ sun behind cloud partly sunny
⛈️ cloud lightning rain thunder
🌤️ sun behind small cloud white
🌥️ sun behind large cloud white
🌦️ sun behind rain cloud white
🌧️ cloud rain
🌨️ cloud snow
🌩️ cloud lightning
🌪️ tornado cloud
🌫️ fog
🌬️ wind blowing
🌀 cyclone
🌈 rainbow
🌂 closed umbrella
☂️ umbrella open
☔ umbrella rain drops
⛱️ umbrella on ground parasol
⚡ high voltage zap
❄️ snowflake snow cold winter
☃️ snowman snow
⛄ snowman without snow
☄️ comet
🔥 fire lit hot
💧 droplet
🌊 water wave ocean
🎃 jack o lantern halloween
🎄 christmas tree
🎆 fireworks
🎇 sparkler
🧨 firecracker
✨ sparkles
🎈 balloon
🎉 party popper tada congrats birthday
🎊 confetti ball
🎋 tanabata tree
🎍 pine decoration bamboo
🎎 japanese dolls
🎏 carp streamer flags
🎐 wind chime
🎑 moon viewing ceremony rice scene
🧧 red envelope
🎀 ribbon
🎁 wrapped gift
🎗️ reminder ribbon
🎟️ admission tickets
🎫 ticket
🎖️ military medal
🏆 trophy
🏅 sports medal
🥇 1st place medal
🥈 2nd place medal
🥉 3rd place medal
⚽ soccer ball
⚾ baseball
🥎 softball
🏀 basketball
🏐 volleyball
🏈 american football
🏉 rugby football
🎾 tennis
🥏 flying disc
🎳 bowling
🏏 cricket game bat ball
🏑 field hockey stick ball
🏒 ice hockey stick puck
🥍 lacrosse
🏓 ping pong table tennis paddle ball
🏸 badminton racquet shuttlecock
🥊 boxing glove
🥋 martial arts uniform
🥅 goal net
⛳ flag in hole golf
⛸️ ice skate
🎣 fishing pole fish
🤿 diving mask
🎽 running shirt sash
🎿 skis ski
🛷 sled
🥌 curling stone
🎯 bullseye dart
🪀 yo
🪁 kite
🔫 water pistol gun
🎱 pool 8 ball 8ball
🔮 crystal ball
🪄 magic wand
🎮 video game
🕹️ joystick
🎰 slot machine
🎲 game die
🧩 puzzle piece jigsaw
🧸 teddy bear
🪅 piñata pinata
🪩 mirror ball
🪆 nesting dolls
♠️ spade suit spades
♥️ heart suit hearts
♦️ diamond suit diamonds
♣️ club suit clubs
♟️ chess pawn
🃏 joker black
🀄 mahjong red dragon
🎴 flower playing cards
🎭 performing arts
🖼️ framed picture frame
🎨 artist palette art
🧵 thread
🪡 sewing needle
🧶 yarn
🪢 knot
👓 glasses eyeglasses
🕶️ sunglasses dark
🥽 goggles
🥼 lab coat
🦺 safety vest
👔 necktie
👕 t shirt tshirt
👖 jeans
🧣 scarf
🧤 gloves
🧥 coat
🧦 socks
👗 dress
👘 kimono
🥻 sari
🩱 one piece swimsuit
🩲 briefs swim brief
🩳 shorts
👙 bikini
👚 womans clothes
🪭 folding hand fan
👛 purse
👜 handbag
👝 clutch bag pouch
🛍️ shopping bags
🎒 backpack school satchel
🩴 thong sandal
👞 mans shoe
👟 running shoe athletic
🥾 hiking boot
🥿 flat shoe
👠 high heeled shoe heel
👡 womans sandal
🩰 ballet shoes
👢 womans boot
🪮 hair pick
👑 crown
👒 womans hat
🎩 top hat tophat
🎓 graduation cap mortar board
🧢 billed cap
🪖 military helmet
⛑️ rescue workers helmet white cross worker
📿 prayer beads
💄 lipstick
💍 ring
💎 gem stone
🔇 muted speaker mute
🔈 speaker low volume
🔉 speaker medium volume sound
🔊 speaker high volume loud sound
📢 loudspeaker
📣 megaphone mega
📯 postal horn
🔔 bell
🔕 bell slash no
🎼 musical score
🎵 musical note
🎶 musical notes
🎙️ studio microphone
🎚️ level slider
🎛️ control knobs
🎤 microphone
🎧 headphone headphones
📻 radio
🎷 saxophone
🪗 accordion
🎸 guitar
🎹 musical keyboard
🎺 trumpet
🎻 violin
🪕 banjo
🥁 drum
🪘 long drum
🪇 maracas
🪈 flute
📱 mobile phone iphone
📲 mobile phone arrow calling
☎️ telephone phone
📞 telephone receiver call phone
📟 pager
📠 fax machine
🔋 battery
🪫 low battery
🔌 electric plug
💻 laptop computer
🖥️ desktop computer
🖨️ printer
⌨️ keyboard
🖱️ computer mouse three button
🖲️ trackball
💽 computer disk minidisc
💾 floppy disk
💿 optical disk cd
📀 dvd
🧮 abacus
🎥 movie camera
🎞️ film frames strip
📽️ film projector
🎬 clapper board
📺 television tv
📷 camera
📸 camera flash
📹 video camera
📼 videocassette vhs
🔍 magnifying glass tilted left mag
🔎 magnifying glass tilted right mag
🕯️ candle
💡 light bulb
🔦 flashlight
🏮 red paper lantern izakaya
🪔 diya lamp
📔 notebook decorative cover
📕 closed book
📖 open book
📗 green book
📘 blue book
📙 orange book
📚 books
📓 notebook
📒 ledger
📃 page curl
📜 scroll
📄 page facing up
📰 newspaper
🗞️ rolled up newspaper roll
📑 bookmark tabs
🔖 bookmark
🏷️ label
💰 money bag moneybag
🪙 coin
💴 yen banknote
💵 dollar banknote
💶 euro banknote
💷 pound banknote
💸 money wings
💳 credit card
🧾 receipt
💹 chart increasing yen
✉️ envelope
📧 e mail email
📨 incoming envelope
📩 envelope arrow
📤 outbox tray
📥 inbox tray
📦 package
📫 closed mailbox raised flag
📪 closed mailbox lowered flag
📬 open mailbox raised flag mail
📭 open mailbox lowered flag no mail
📮 postbox
🗳️ ballot box
✏️ pencil pencil2
✒️ black nib
🖋️ fountain pen lower left
🖊️ pen lower left ballpoint
🖌️ paintbrush lower left
🖍️ crayon lower left
📝 memo pencil
💼 briefcase
📁 file folder
📂 open file folder
🗂️ card index dividers
📅 calendar date
📆 tear off calendar
🗒️ spiral notepad note pad
🗓️ spiral calendar pad
📇 card index
📈 chart increasing upwards trend
📉 chart decreasing downwards trend
📊 bar chart
📋 clipboard
📌 pushpin
📍 round pushpin
📎 paperclip
🖇️ linked paperclips
📏 straight ruler
📐 triangular ruler
✂️ scissors
🗃️ card file box
🗄️ file cabinet
🗑️ wastebasket
🔒 locked lock
🔓 unlocked unlock
🔏 locked pen lock ink
🔐 locked key closed lock
🔑 key
🗝️ old key
🔨 hammer
🪓 axe
⛏️ pick
⚒️ hammer pick
🛠️ hammer wrench
🗡️ dagger knife
⚔️ crossed swords
💣 bomb
🪃 boomerang
🏹 bow arrow
🛡️ shield
🪚 carpentry saw
🔧 wrench
🪛 screwdriver
🔩 nut bolt
⚙️ gear
🗜️ clamp compression
⚖️ balance scale scales
🦯 white cane probing
🔗 link
⛓️ chains
🪝 hook
🧰 toolbox
🧲 magnet
🪜 ladder
⚗️ alembic
🧪 test tube
🧫 petri dish
🧬 dna
🔬 microscope
🔭 telescope
📡 satellite antenna
💉 syringe
🩸 drop blood
💊 pill
🩹 adhesive bandage
🩼 crutch
🩺 stethoscope
🩻 x ray
🚪 door
🛗 elevator
🪞 mirror
🪟 window
🛏️ bed
🛋️ couch lamp
🪑 chair
🚽 toilet
🪠 plunger
🚿 shower
🛁 bathtub
🪤 mouse trap
🪒 razor
🧴 lotion bottle
🧷 safety pin
🧹 broom
🧺 basket
🧻 roll paper
🪣 bucket
🧼 soap
🫧 bubbles
🪥 toothbrush
🧽 sponge
🧯 fire extinguisher
🛒 shopping cart
🚬 cigarette smoking
⚰️ coffin
🪦 headstone
⚱️ funeral urn
🧿 nazar amulet
🪬 hamsa
🗿 moai moyai
🪧 placard
🪪 identification card
🏧 atm sign
🚮 litter in bin sign put its place
🚰 potable water
♿ wheelchair symbol
🚹 mens room
🚺 womens room
🚻 restroom
🚼 baby symbol
🚾 water closet wc
🛂 passport control
🛃 customs
🛄 baggage claim
🛅 left luggage
⚠️ warning
🚸 children crossing
⛔ no entry
🚫 prohibited no entry sign
🚳 no bicycles
🚭 no smoking
🚯 no littering do not litter
🚱 non potable water
🚷 no pedestrians
📵 no mobile phones
🔞 no one under eighteen underage
☢️ radioactive sign
☣️ biohazard sign
⬆️ up arrow
↗️ up right arrow upper
➡️ right arrow
↘️ down right arrow lower
⬇️ down arrow
↙️ down left arrow lower
⬅️ left arrow
↖️ up left arrow upper
↕️ up down arrow
↔️ left right arrow
↩️ right arrow curving left leftwards hook
↪️ left arrow curving right hook
⤴️ right arrow curving up heading
⤵️ right arrow curving down heading
🔃 clockwise vertical arrows
🔄 counterclockwise arrows button
🔙 back arrow
🔚 end arrow
🔛 on arrow
🔜 soon arrow
🔝 top arrow
🛐 place worship
⚛️ atom symbol
🕉️ om symbol
✡️ star david
☸️ wheel dharma
☯️ yin yang
✝️ latin cross
☦️ orthodox cross
☪️ star crescent
☮️ peace symbol
🕎 menorah nine branches
🔯 dotted six pointed star
🪯 khanda
♈ aries
♉ taurus
♊ gemini
♋ cancer
♌ leo
♍ virgo
♎ libra
♏ scorpio scorpius
♐ sagittarius
♑ capricorn
♒ aquarius
♓ pisces
⛎ ophiuchus
🔀 shuffle tracks button twisted rightwards arrows
🔁 repeat button
🔂 repeat single button one
▶️ play button arrow forward
⏩ fast forward button
⏭️ next track button black right pointing double triangle vertical bar
⏯️ play or pause button black right pointing triangle double vertical bar
◀️ reverse button arrow backward
⏪ fast reverse button rewind
⏮️ last track button previous black left pointing double triangle vertical bar
🔼 upwards button arrow up small
⏫ fast up button arrow double
🔽 downwards button arrow down small
⏬ fast down button arrow double
⏸️ pause button double vertical bar
⏹️ stop button black square for
⏺️ record button black circle for
⏏️ eject button symbol
🎦 cinema
🔅 dim button low brightness
🔆 bright button high brightness
📶 antenna bars signal strength
🛜 wireless
📳 vibration mode
📴 mobile phone off
♀️ female sign
♂️ male sign
⚧️ transgender symbol
✖️ multiply heavy multiplication x
➕ plus heavy sign
➖ minus heavy sign
➗ divide heavy division sign
🟰 heavy equals sign
♾️ infinity
‼️ double exclamation mark bangbang
⁉️ exclamation question mark interrobang
❓ red question mark
❔ white question mark grey
❕ white exclamation mark grey
❗ red exclamation mark heavy
〰️ wavy dash
💱 currency exchange
💲 heavy dollar sign
⚕️ medical symbol
♻️ recycling symbol recycle
⚜️ fleur de lis
🔱 trident emblem
📛 name badge
🔰 japanese symbol for beginner
⭕ hollow red circle o
✅ check mark button white done yes
☑️ check box ballot
✔️ check mark heavy
❌ cross mark x no wrong
❎ cross mark button negative squared
➰ curly loop
➿ double curly loop
〽️ part alternation mark
✳️ eight spoked asterisk
✴️ eight pointed star black
❇️ sparkle
©️ copyright
®️ registered
™️ trade mark tm
#️⃣ keycap # hash
*️⃣ keycap * asterisk
0️⃣ keycap 0 zero
1️⃣ keycap 1 one
2️⃣ keycap 2 two
3️⃣ keycap 3 three
4️⃣ keycap 4 four
5️⃣ keycap 5 five
6️⃣ keycap 6 six
7️⃣ keycap 7 seven
8️⃣ keycap 8 eight
9️⃣ keycap 9 nine
🔟 keycap 10 ten
🔠 input latin uppercase capital abcd
🔡 input latin lowercase abcd
🔢 input numbers 1234
🔣 input symbols
🔤 input latin letters abc
🅰️ a button blood type
🆎 ab button blood type
🅱️ b button blood type
🆑 cl button
🆒 cool button
🆓 free button
ℹ️ information source
🆔 id button
Ⓜ️ circled m
🆕 new button
🆖 ng button
🅾️ o button blood type o2
🆗 ok button
🅿️ p button parking
🆘 sos button
🆙 up button
🆚 vs button
🈁 japanese here button koko
🈂️ japanese service charge button sa
🈷️ japanese monthly amount button u6708
🈶 japanese not free charge button u6709
🈯 japanese reserved button u6307
🉐 japanese bargain button ideograph advantage
🈹 japanese discount button u5272
🈚 japanese free charge button u7121
🈲 japanese prohibited button u7981
🉑 japanese acceptable button accept
🈸 japanese application button u7533
🈴 japanese passing grade button u5408
🈳 japanese vacancy button u7a7a
㊗️ japanese congratulations button
㊙️ japanese secret button
🈺 japanese open for business button u55b6
🈵 japanese no vacancy button u6e80
🔴 red circle
🟠 orange circle
🟡 yellow circle
🟢 green circle
🔵 blue circle large
🟣 purple circle
🟤 brown circle
⚫ black circle
⚪ white circle
🟥 red square
🟧 orange square
🟨 yellow square
🟩 green square
🟦 blue square
🟪 purple square
🟫 brown square
⬛ black large square
⬜ white large square
◼️ black medium square
◻️ white medium square
◾ black medium small square
◽ white medium small square
▪️ black small square
▫️ white small square
🔶 large orange diamond
🔷 large blue diamond
🔸 small orange diamond
🔹 small blue diamond
🔺 red triangle pointed up small
🔻 red triangle pointed down small
💠 diamond a dot shape inside
🔘 radio button
🔳 white square button
🔲 black square button
🏁 chequered flag checkered
🚩 triangular flag on post
🎌 crossed flags
🏴 black flag waving
🏳️ white flag waving
🏳️‍🌈 rainbow flag
🏳️‍⚧️ transgender flag
🏴‍☠️ pirate flag
🇦🇨 ascension island flag for
🇦🇩 andorra flag for
🇦🇪 united arab emirates flag for
🇦🇫 afghanistan flag for
🇦🇬 antigua barbuda flag for
🇦🇮 anguilla flag for
🇦🇱 albania flag for
🇦🇲 armenia flag for
🇦🇴 angola flag for
🇦🇶 antarctica flag for
🇦🇷 argentina flag for
🇦🇸 american samoa flag for
🇦🇹 austria flag for
🇦🇺 australia flag for
🇦🇼 aruba flag for
🇦🇽 åland islands flag for aland
🇦🇿 azerbaijan flag for
🇧🇦 bosnia herzegovina flag for
🇧🇧 barbados flag for
🇧🇩 bangladesh flag for
🇧🇪 belgium flag for
🇧🇫 burkina faso flag for
🇧🇬 bulgaria flag for
🇧🇭 bahrain flag for
🇧🇮 burundi flag for
🇧🇯 benin flag for
🇧🇱 st barthélemy flag for barthelemy
🇧🇲 bermuda flag for
🇧🇳 brunei flag for
🇧🇴 bolivia flag for
🇧🇶 caribbean netherlands flag for
🇧🇷 brazil flag for
🇧🇸 bahamas flag for
🇧🇹 bhutan flag for
🇧🇻 bouvet island flag for
🇧🇼 botswana flag for
🇧🇾 belarus flag for
🇧🇿 belize flag for
🇨🇦 canada flag for
🇨🇨 cocos keeling islands flag for
🇨🇩 congo kinshasa flag for
🇨🇫 central african republic flag for
🇨🇬 congo brazzaville flag for
🇨🇭 switzerland flag for
🇨🇮 côte divoire flag for cote
🇨🇰 cook islands flag for
🇨🇱 chile flag for
🇨🇲 cameroon flag for
🇨🇳 china flag for cn
🇨🇴 colombia flag for
🇨🇵 clipperton island flag for
🇨🇷 costa rica flag for
🇨🇺 cuba flag for
🇨🇻 cape verde flag for
🇨🇼 curaçao flag for curacao
🇨🇽 christmas island flag for
🇨🇾 cyprus flag for
🇨🇿 czechia flag for czech republic
🇩🇪 germany flag for de
🇩🇬 diego garcia flag for
🇩🇯 djibouti flag for
🇩🇰 denmark flag for
🇩🇲 dominica flag for
🇩🇴 dominican republic flag for
🇩🇿 algeria flag for
🇪🇦 ceuta melilla flag for
🇪🇨 ecuador flag for
🇪🇪 estonia flag for
🇪🇬 egypt flag for
🇪🇭 western sahara flag for
🇪🇷 eritrea flag for
🇪🇸 spain flag for es
🇪🇹 ethiopia flag for
🇪🇺 european union flag for eu
🇫🇮 finland flag for
🇫🇯 fiji flag for
🇫🇰 falkland islands flag for
🇫🇲 micronesia flag for
🇫🇴 faroe islands flag for
🇫🇷 france flag for fr
🇬🇦 gabon flag for
🇬🇧 united kingdom flag for gb uk
🇬🇩 grenada flag for
🇬🇪 georgia flag for
🇬🇫 french guiana flag for
🇬🇬 guernsey flag for
🇬🇭 ghana flag for
🇬🇮 gibraltar flag for
🇬🇱 greenland flag for
🇬🇲 gambia flag for
🇬🇳 guinea flag for
🇬🇵 guadeloupe flag for
🇬🇶 equatorial guinea flag for
🇬🇷 greece flag for
🇬🇸 south georgia sandwich islands flag for
🇬🇹 guatemala flag for
🇬🇺 guam flag for
🇬🇼 guinea bissau flag for
🇬🇾 guyana flag for
🇭🇰 hong kong sar china flag for
🇭🇲 heard island mcdonald islands flag for
🇭🇳 honduras flag for
🇭🇷 croatia flag for
🇭🇹 haiti flag for
🇭🇺 hungary flag for
🇮🇨 canary islands flag for
🇮🇩 indonesia flag for
🇮🇪 ireland flag for
🇮🇱 israel flag for
🇮🇲 isle man flag for
🇮🇳 india flag for
🇮🇴 british indian ocean territory flag for
🇮🇶 iraq flag for
🇮🇷 iran flag for
🇮🇸 iceland flag for
🇮🇹 italy flag for it
🇯🇪 jersey flag for
🇯🇲 jamaica flag for
🇯🇴 jordan flag for
🇯🇵 japan flag for jp
🇰🇪 kenya flag for
🇰🇬 kyrgyzstan flag for
🇰🇭 cambodia flag for
🇰🇮 kiribati flag for
🇰🇲 comoros flag for
🇰🇳 st kitts nevis flag for
🇰🇵 north korea flag for
🇰🇷 south korea flag for kr
🇰🇼 kuwait flag for
🇰🇾 cayman islands flag for
🇰🇿 kazakhstan flag for
🇱🇦 laos flag for
🇱🇧 lebanon flag for
🇱🇨 st lucia flag for
🇱🇮 liechtenstein flag for
🇱🇰 sri lanka flag for
🇱🇷 liberia flag for
🇱🇸 lesotho flag for
🇱🇹 lithuania flag for
🇱🇺 luxembourg flag for
🇱🇻 latvia flag for
🇱🇾 libya flag for
🇲🇦 morocco flag for
🇲🇨 monaco flag for
🇲🇩 moldova flag for
🇲🇪 montenegro flag for
🇲🇫 st martin flag for
🇲🇬 madagascar flag for
🇲🇭 marshall islands flag for
🇲🇰 north macedonia flag for
🇲🇱 mali flag for
🇲🇲 myanmar burma flag for
🇲🇳 mongolia flag for
🇲🇴 macao sar china flag for macau
🇲🇵 northern mariana islands flag for
🇲🇶 martinique flag for
🇲🇷 mauritania flag for
🇲🇸 montserrat flag for
🇲🇹 malta flag for
🇲🇺 mauritius flag for
🇲🇻 maldives flag for
🇲🇼 malawi flag for
🇲🇽 mexico flag for
🇲🇾 malaysia flag for
🇲🇿 mozambique flag for
🇳🇦 namibia flag for
🇳🇨 new caledonia flag for
🇳🇪 niger flag for
🇳🇫 norfolk island flag for
🇳🇬 nigeria flag for
🇳🇮 nicaragua flag for
🇳🇱 netherlands flag for
🇳🇴 norway flag for
🇳🇵 nepal flag for
🇳🇷 nauru flag for
🇳🇺 niue flag for
🇳🇿 new zealand flag for
🇴🇲 oman flag for
🇵🇦 panama flag for
🇵🇪 peru flag for
🇵🇫 french polynesia flag for
🇵🇬 papua new guinea flag for
🇵🇭 philippines flag for
🇵🇰 pakistan flag for
🇵🇱 poland flag for
🇵🇲 st pierre miquelon flag for
🇵🇳 pitcairn islands flag for
🇵🇷 puerto rico flag for
🇵🇸 palestinian territories flag for
🇵🇹 portugal flag for
🇵🇼 palau flag for
🇵🇾 paraguay flag for
🇶🇦 qatar flag for
🇷🇪 réunion flag for reunion
🇷🇴 romania flag for
🇷🇸 serbia flag for
🇷🇺 russia flag for ru
🇷🇼 rwanda flag for
🇸🇦 saudi arabia flag for
🇸🇧 solomon islands flag for
🇸🇨 seychelles flag for
🇸🇩 sudan flag for
🇸🇪 sweden flag for
🇸🇬 singapore flag for
🇸🇭 st helena ascension tristan da cunha flag for
🇸🇮 slovenia flag for
🇸🇯 svalbard jan mayen flag for
🇸🇰 slovakia flag for
🇸🇱 sierra leone flag for
🇸🇲 san marino flag for
🇸🇳 senegal flag for
🇸🇴 somalia flag for
🇸🇷 suriname flag for
🇸🇸 south sudan flag for
🇸🇹 são tomé príncipe flag for sao tome principe
🇸🇻 el salvador flag for
🇸🇽 sint maarten flag for
🇸🇾 syria flag for
🇸🇿 eswatini flag for swaziland
🇹🇦 tristan da cunha flag for
🇹🇨 turks caicos islands flag for
🇹🇩 chad flag for
🇹🇫 french southern antarctic lands flag for territories
🇹🇬 togo flag for
🇹🇭 thailand flag for
🇹🇯 tajikistan flag for
🇹🇰 tokelau flag for
🇹🇱 timor leste flag for
🇹🇲 turkmenistan flag for
🇹🇳 tunisia flag for
🇹🇴 tonga flag for
🇹🇷 türkiye flag for turkey tr
🇹🇹 trinidad tobago flag for
🇹🇻 tuvalu flag for
🇹🇼 taiwan flag for
🇹🇿 tanzania flag for
🇺🇦 ukraine flag for
🇺🇬 uganda flag for
🇺🇲 u s outlying islands flag for us
🇺🇳 united nations
🇺🇸 united states flag for us
🇺🇾 uruguay flag for
🇺🇿 uzbekistan flag for
🇻🇦 vatican city flag for
🇻🇨 st vincent grenadines flag for
🇻🇪 venezuela flag for
🇻🇬 british virgin islands flag for
🇻🇮 u s virgin islands flag for us
🇻🇳 vietnam flag for
🇻🇺 vanuatu flag for
🇼🇫 wallis futuna flag for
🇼🇸 samoa flag for
🇽🇰 kosovo flag for
🇾🇪 yemen flag for
🇾🇹 mayotte flag for
🇿🇦 south africa flag for
🇿🇲 zambia flag for
🇿🇼 zimbabwe flag for
🏴󠁧󠁢󠁥󠁮󠁧󠁿 england
🏴󠁧󠁢󠁳󠁣󠁴󠁿 scotland
🏴󠁧󠁢󠁷󠁬󠁳󠁿 wales
''';

/// The emoji that come in skin tones.
const String oskEmojiToned =
    '👋 🤚 🖐️ ✋ 🖖 🫱 🫲 🫳 🫴 🫷 🫸 👌 🤌 🤏 ✌️ 🤞 🫰 🤟 🤘 🤙 👈 👉 👆 🖕 👇 ☝️ 🫵 👍 👎 ✊ 👊 🤛 🤜 👏 🙌 🫶 👐 🤲 🤝 🙏 ✍️ 💅 🤳 💪 🦵 🦶 👂 🦻 👃 👶 🧒 👦 👧 🧑 👱 👨 🧔 👩 🧑‍🦰 🧑‍🦱 🧑‍🦳 🧑‍🦲 🧓 👴 👵 🙍 🙎 🙅 🙆 💁 🙋 🧏 🙇 🤦 🤷 🧑‍⚕️ 🧑‍🎓 🧑‍🏫 🧑‍⚖️ 🧑‍🌾 🧑‍🍳 🧑‍🔧 🧑‍🏭 🧑‍💼 🧑‍🔬 🧑‍💻 🧑‍🎤 🧑‍🎨 🧑‍✈️ 🧑‍🚀 🧑‍🚒 👮 🕵️ 💂 🥷 👷 🫅 🤴 👸 👳 👲 🧕 🤵 👰 🤰 🫃 🫄 🤱 🧑‍🍼 👼 🎅 🤶 🧑‍🎄 🦸 🦹 🧙 🧚 🧛 🧜 🧝 💆 💇 🚶 🧍 🧎 🧑‍🦯 🧑‍🦼 🧑‍🦽 🏃 💃 🕺 🕴️ 👯 🧖 🧗 🏇 🏂 🏌️ 🏄 🚣 🏊 ⛹️ 🏋️ 🚴 🚵 🤸 🤼 🤽 🤾 🤹 🧘 🛀 🛌 👭 👫 👬 💏 💑';
