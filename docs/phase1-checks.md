# Phase 1 acceptance — 0.2.5+9 owner trial

Android source 82c3077, server reference 99adb49. These are separate revisions. Do not deploy the trial branch over the server. Keep the signing workflow restricted to private, reviewed release environments. Never place a portrait or signing files in the public checkout.

The phase1 widget tests simulate Android recognition and synthesis, an authenticated trial, and the HTTPS transport. They check language selection, consent before transmission, a single current-text payload and one spoken response. They cannot measure real speech accuracy, OTP delivery, OpenAI output, or physical audio.

## फ़ोन पर जाँच
- पुराना ऐप हटाए बिना अपडेट करें। अगर Android नया इंस्टॉल या डेटा हटाने को कहे तो रुकें। संस्करण और पुराना डेटा देखें।
- ईमेल लॉगिन के बाद ऐप दोबारा खोलें। वैध सत्र में फिर OTP नहीं माँगना चाहिए। OTP किसी से साझा न करें।
- Settings में भाषा चुनें। आवाज़ का नमूना सुनें। गति और सुर बदलकर ऐप दोबारा खोलें।
- साधारण माइक में नीचे का वाक्य बोलें। स्क्रीन पर शब्द मिलाएँ। पहली बार अनुमति देने से पहले ऑनलाइन सवाल नहीं जाना चाहिए। जवाब एक बार सुनाई देना चाहिए। हर भाषा में जो शब्द गलत दिखे या आवाज़ न आई, वह दर्ज करें।
  - हिंदी — आकाश कैसा है
  - ओड़िया — ଆକାଶ କେମିତି ଅଛି
  - English — What color is the sky
  - বাংলা — আকাশ কেমন
  - తెలుగు — ఆకాశం ఎలా ఉంది
  - தமிழ் — வானம் என்ன நிறம்
- माइक अनुमति रोकें और फिर दें। इंटरनेट बंद करके त्रुटि और पुनः प्रयास देखें। निजी जानकारी वाले सवालों का उपयोग न करें।
- मूल फ़ोटो अभी शामिल नहीं है। निजी फ़ोटो फ़ोन पर Settings में Import default Chutki portrait once से चुन सकते हैं।
