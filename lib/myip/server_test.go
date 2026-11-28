package myip

import (
	"net/http"
	"net/http/httptest"
	"testing"

	"bramp.net/myip/lib/conf"
	"github.com/gorilla/handlers"
	"github.com/gorilla/mux"
)

func TestSSLRedirectWithProxyHeaders(t *testing.T) {
	r := mux.NewRouter()
	r.Use(handlers.ProxyHeaders)
	Register(r, &conf.Config{
		Debug: false,
		Host:  "ip.bramp.net",
		Host4: "ip4.bramp.net",
		Host6: "ip6.bramp.net",
	})

	t.Run("HTTPS via X-Forwarded-Proto does not redirect", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "http://ip.bramp.net/config.js", nil)
		req.Header.Set("X-Forwarded-Proto", "https")
		rec := httptest.NewRecorder()

		r.ServeHTTP(rec, req)

		if rec.Code != http.StatusOK {
			t.Fatalf("status = %d, want %d (Location: %q)", rec.Code, http.StatusOK, rec.Header().Get("Location"))
		}
		if sts := rec.Header().Get("Strict-Transport-Security"); sts == "" {
			t.Errorf("expected Strict-Transport-Security header on HTTPS request")
		}
	})

	t.Run("HTTP redirects to HTTPS", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "http://ip.bramp.net/config.js", nil)
		req.Header.Set("X-Forwarded-Proto", "http")
		rec := httptest.NewRecorder()

		r.ServeHTTP(rec, req)

		if rec.Code != http.StatusMovedPermanently {
			t.Fatalf("status = %d, want %d", rec.Code, http.StatusMovedPermanently)
		}
		wantLoc := "https://ip.bramp.net/config.js"
		if got := rec.Header().Get("Location"); got != wantLoc {
			t.Errorf("Location = %q, want %q", got, wantLoc)
		}
	})
}
