// set the actual visibility
function changeLanguage(code) {
    document.querySelectorAll('body [lang]').forEach(el => el.hidden = el.lang !== code);
    document.documentElement.lang = code;
}

function switchLanguage () {
    // get and change cookie, then call changeLanguage
    let currentLang = Cookies.get('lang') === 'en' ? 'de' : 'en';
    Cookies.set('lang', currentLang, { expires : 365, path: "/", sameSite: 'strict'})
    changeLanguage(currentLang);
}

function initLanguage() {
    // get cookie, then call changeLanguage
    let currentLang = Cookies.get('lang') === 'en' ? 'en' : 'de';
    changeLanguage(currentLang);
}

// Listener to Element with id="switch-lang"
document.getElementById('switch-lang').addEventListener('click', function () {
    switchLanguage();
});

// Init

// Check if language cookie already exists.
if (Cookies.get('lang')) {
    var lang = Cookies.get('lang');
    changeLanguage(lang);
} else {
    // If the cookie is not set, default to English and hide German.
    Cookies.set('lang', 'en', { expires : 365, path: "/", sameSite: 'strict'});
    changeLanguage('en');
}

initLanguage();

// EOF language.js
