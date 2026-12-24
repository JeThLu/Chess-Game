default	rel

; external functions go here
extern winfb_open
extern winfb_pixels
extern winfb_present
extern winfb_poll
extern winfb_close

; Program constant variables go here
%define WINDOW_WIDTH		640
%define WINDOW_HEIGHT		480
%define EVENT_QUIT		1
%define	EVENT_KEY		2
%define X11_KEY_SIM_ESCAPE_KEY	0xff1b

section	.rodata
title	db	"Chess game",0

section .bss
handle		resq	1
pixels		resq	1
event_code	resq	1
frame		resq	1

section	.text
global	_start

_start:
	and	rsp,-16	; Remove 16 from the stack pointer so as to include important data

_open_window:
	mov	edi,WINDOW_WIDTH	; Pass the window width in pixels to the winfb_open function
	mov	esi,WINDOW_HEIGHT	; Pass the window height in pixels to the winfb_open function
	lea	rdx,[title]		; Pass the title pointer to the winfb_open function
	call	winfb_open		; Call the winfb_open function
	ret				; Return the function
