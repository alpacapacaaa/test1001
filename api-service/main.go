package main

import (
	"encoding/json"
	"log"
	"net/http"
	"os"
	"strings"
	"time"

	"github.com/golang-jwt/jwt/v5"
	"github.com/labstack/echo/v4"
	"github.com/labstack/echo/v4/middleware"
)

// JWT 서명 키는 환경변수로만 받는다. 코드에 기본값을 두지 않는다.
var signingKey []byte

func loadJWTSecret() []byte {
	s := os.Getenv("JWT_SECRET")
	if len(s) < 32 {
		log.Fatal("JWT_SECRET 환경변수가 없거나 32자 미만입니다 (예: openssl rand -base64 48)")
	}
	return []byte(s)
}

func jwtSecret() []byte {
	return signingKey
}

func authServiceURL() string {
	u := os.Getenv("AUTH_SERVICE_URL")
	if u == "" {
		u = "http://localhost:8081"
	}
	return u
}

// Authorization 헤더의 Bearer 토큰을 검증하고 사용자 이름을 돌려준다
func verifyToken(c echo.Context) (string, error) {
	header := c.Request().Header.Get("Authorization")
	raw := strings.TrimPrefix(header, "Bearer ")
	// 서명 알고리즘을 HS256 으로 고정하고 만료(exp) 클레임을 필수로 요구한다
	token, err := jwt.Parse(raw, func(t *jwt.Token) (interface{}, error) {
		return jwtSecret(), nil
	}, jwt.WithValidMethods([]string{jwt.SigningMethodHS256.Alg()}), jwt.WithExpirationRequired())
	if err != nil || !token.Valid {
		return "", echo.ErrUnauthorized
	}
	claims, ok := token.Claims.(jwt.MapClaims)
	if !ok {
		return "", echo.ErrUnauthorized
	}
	sub, _ := claims["sub"].(string)
	return sub, nil
}

func me(c echo.Context) error {
	username, err := verifyToken(c)
	if err != nil {
		return c.JSON(http.StatusUnauthorized, echo.Map{"error": "invalid token"})
	}
	return c.JSON(http.StatusOK, echo.Map{"username": username})
}

// api-service 가 auth-service 를 HTTP 로 호출해서 상태를 함께 확인한다
func health(c echo.Context) error {
	authStatus := "unknown"
	client := http.Client{Timeout: 2 * time.Second}
	resp, err := client.Get(authServiceURL() + "/health")
	if err == nil {
		defer resp.Body.Close()
		var body map[string]interface{}
		if json.NewDecoder(resp.Body).Decode(&body) == nil {
			authStatus = "reachable"
		}
	} else {
		authStatus = "unreachable"
	}
	return c.JSON(http.StatusOK, echo.Map{
		"status":       "ok",
		"service":      "api",
		"auth_service": authStatus,
	})
}

func main() {
	signingKey = loadJWTSecret()

	e := echo.New()
	e.Use(middleware.Logger())
	e.Use(middleware.Recover())

	e.GET("/health", health)
	e.GET("/me", me)

	port := os.Getenv("PORT")
	if port == "" {
		port = "8082"
	}
	e.Logger.Fatal(e.Start(":" + port))
}
