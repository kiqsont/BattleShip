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
	"path/filepath"
	"runtime"
	"strings"
	"time"
)

//go:embed web
var embedded embed.FS

func main() {
	portFlag := flag.Int("port", 0, "listen port (0 = pick a free port)")
	noopen := flag.Bool("noopen", false, "do not open the browser automatically")
	flag.Parse()

	registerMime()

	// 单实例：已有一个实例在跑时直接复用它的地址，避免反复双击堆出多个服务。
	if *portFlag == 0 {
		if url, ok := runningInstance(); ok {
			fmt.Println("BattleShip Web 已在运行:", url)
			if !*noopen {
				openBrowser(url)
			}
			return
		}
	}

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

	if f := stateFile(); f != "" {
		_ = os.WriteFile(f, []byte(fmt.Sprint(addr.Port)), 0o644)
		defer func() { _ = os.Remove(f) }()
	}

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

// stateFile 返回记录当前实例端口的文件，用于单实例复用。
func stateFile() string {
	dir, err := os.UserConfigDir()
	if err != nil {
		return ""
	}
	dir = filepath.Join(dir, "BattleShipWeb")
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return ""
	}
	return filepath.Join(dir, "port")
}

// runningInstance 通过端口文件探测已有实例是否存活，返回它的访问地址。
func runningInstance() (string, bool) {
	f := stateFile()
	if f == "" {
		return "", false
	}
	raw, err := os.ReadFile(f)
	if err != nil {
		return "", false
	}
	port := strings.TrimSpace(string(raw))
	if port == "" {
		return "", false
	}
	url := "http://127.0.0.1:" + port + "/"
	client := &http.Client{Timeout: 800 * time.Millisecond}
	resp, err := client.Get(url)
	if err != nil {
		return "", false
	}
	_ = resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return "", false
	}
	return url, true
}

func openBrowser(url string) {
	switch runtime.GOOS {
	case "darwin":
		// macOS：open 会交给默认浏览器处理
		_ = exec.Command("open", url).Start()
	case "windows":
		err := exec.Command("rundll32", "url.dll,FileProtocolHandler", url).Start()
		if err == nil {
			return
		}
		_ = exec.Command("cmd", "/c", "start", "", url).Start()
	default:
		_ = exec.Command("xdg-open", url).Start()
	}
}
