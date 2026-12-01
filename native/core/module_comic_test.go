package core

import (
	"context"
	"path/filepath"
	"testing"
)

func TestComicModuleAnswersPingAndIsNotVideo(t *testing.T) {
	module, err := readModule(filepath.Join("..", "..", "modules", "jmcomic"))
	if err != nil {
		t.Fatal(err)
	}
	if module.descriptor().Kind != "comic" || module.manifest.ID != "jmcomic" {
		t.Fatalf("descriptor = %+v", module.descriptor())
	}
	provider := module.provider(&moduleTestHost{state: map[string][]byte{}})
	script, ok := provider.(*jsProvider)
	if !ok {
		t.Fatal("comic module did not load as a script")
	}
	var result map[string]any
	if err := script.call(context.Background(), "ping", &result); err != nil || result["ok"] != true {
		t.Fatalf("ping = %+v, %v", result, err)
	}
}
