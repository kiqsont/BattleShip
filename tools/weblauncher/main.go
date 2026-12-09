package main

import (
	"embed"
	"flag"
	"fmt"
	"io/fs"
	"mime"
	"net"
	"net/http"
	"os"
	"os/exec"
	"path"
	"strings"
)

//go:embed web
var embedded embed.FS

func main() {
	portFlag := flag.Int("port", 0, "listen port (0 = pick a free port)")
	noopen := flag.Bool("noopen", false, "do not open the browser automatically")
	flag.Parse()

	registerMime()

	sub, err := fs.Sub(embedded, "web")
	if err != nil {
		fmt.Println("embed error:", err)
		os.Exit(1)
	}

	fileServer := http.FileServer(http.FS(sub))
	handler := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		clean := strings.TrimPrefix(path.Clean(r.URL.Path), "/")
		if clean == "" || clean == "." {
			clean = "index.html"
		}
		if _, err := fs.Stat(sub, clean); err != nil {
			if !strings.Contains(path.Base(clean), ".") {
				r2 := r.Clone(r.Context())
				r2.URL.Path = "/"
				fileServer.ServeHTTP(w, r2)
				return
			}
			http.NotFound(w, r)
			return
		}
		w.Header().Set("Cache-Control", "no-cache")
		fileServer.ServeHTTP(w, r)
	})

	ln, err := net.Listen("tcp", fmt.Sprintf("127.0.0.1:%d", *portFlag))
	if err != nil {
		fmt.Println("listen error:", err)
		os.Exit(1)
	}
	addr := ln.Addr().(*net.TCPAddr)
	url := fmt.Sprintf("http://127.0.0.1:%d/", addr.Port)

	fmt.Println("==============================================")
	fmt.Println(" BattleShip Web")
	fmt.Println(" " + url)
	fmt.Println("==============================================")
	fmt.Println(" Browser should open automatically.")
	fmt.Println(" Close this window to stop the server.")
	fmt.Println()

	if !*noopen {
		openBrowser(url)
	}

	if err := http.Serve(ln, handler); err != nil {
		fmt.Println("server stopped:", err)
	}
}

func registerMime() {
	_ = mime.AddExtensionType(".wasm", "application/wasm")
	_ = mime.AddExtensionType(".otf", "font/otf")
	_ = mime.AddExtensionType(".ttf", "font/ttf")
	_ = mime.AddExtensionType(".woff", "font/woff")
	_ = mime.AddExtensionType(".woff2", "font/woff2")
	_ = mime.AddExtensionType(".js", "text/javascript; charset=utf-8")
	_ = mime.AddExtensionType(".mjs", "text/javascript; charset=utf-8")
	_ = mime.AddExtensionType(".json", "application/json; charset=utf-8")
}

func openBrowser(url string) {
	err := exec.Command("rundll32", "url.dll,FileProtocolHandler", url).Start()
	if err == nil {
		return
	}
	_ = exec.Command("cmd", "/c", "start", "", url).Start()
}
