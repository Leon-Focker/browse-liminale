let currentLang = 'en';

// set the actual visibility
function changeLanguage(code) {
    document.querySelectorAll('body [lang]').forEach(el => el.hidden = el.lang !== code);
    document.documentElement.lang = code;
}

function switchLanguage () {
    if (currentLang === 'en') {
	currentLang = 'de'
    } else {
	currentLang = 'en'
    }
    changeLanguage(currentLang);
}

function initLanguage() {
    changeLanguage('en');
}

document.getElementById('switch-lang').addEventListener('click', function () {
    switchLanguage();
});
      
