
const Cookies = {
    get: function(name) {
        const match = document.cookie.match(new RegExp('(^| )' + name + '=([^;]+)'));
        return match ? decodeURIComponent(match[2]) : undefined;
    },
    set: function(name, value, options = {}) {
        let cookieString = `${encodeURIComponent(name)}=${encodeURIComponent(value)}`;
        
        if (options.expires) {
            const date = new Date();
            date.setTime(date.getTime() + (options.expires * 24 * 60 * 60 * 1000));
            cookieString += `; expires=${date.toUTCString()}`;
        }
        if (options.path) cookieString += `; path=${options.path}`;
        if (options.sameSite) cookieString += `; SameSite=${options.sameSite}`;
        
        document.cookie = cookieString;
    }
};

// EOF cookies.js
