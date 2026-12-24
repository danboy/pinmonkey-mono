.PHONY: start

start:
	@if [ -n "$$TMUX" ]; then \
		tmux send-keys "cd $(CURDIR)/api && pm2 start process.json && pm2 logs pinmonkey" C-m; \
		tmux split-window -v; \
		tmux send-keys "cd $(CURDIR)/app && npm start" C-m; \
		tmux select-pane -t 0; \
	else \
		(cd api && pm2 start process.json) & \
		(cd app && npm start); \
	fi
