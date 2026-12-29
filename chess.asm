default	rel

; external functions go here
extern	winfb_open
extern	winfb_pixels
extern	winfb_present
extern	winfb_poll
extern	winfb_close
extern	winfb_width
extern	winfb_height

; Extra files go here
%include "tools.asm"

; Program constant variables go here
%define EVENT_QUIT		1
%define	EVENT_KEY		2
%define EVENT_RESIZE		3
%define X11_KEY_SIM_ESCAPE_KEY	0xff1b

section	.rodata
title	db	"Chess game",0
debug1	db	"!",0
error1	db	"An error occured while trying to create the window",10,0
error2	db	"An error occured while fetching the pixel buffer",10,0

section .bss
handle		resq	1	; Contains the output of winfb_open
pixels		resq	1	; Pointer to the pixel buffer
eventCode	resq	1	; Stores the event code
frame		resd	1	; 4 byte animation frame counter
exitCode	resq	1	; Exit code of the program

section	.data:
WINDOW_WIDTH	dq	640
WINDOW_HEIGHT	dq	480

section	.text
global	_start

; Function list:
;	_start
;	_exit
;	_fetchPixelBuffer

_start:
	and	rsp,-16					; Remove 16 from the stack pointer so as to include important data

	; Open a gui window
	mov	edi,[WINDOW_WIDTH]			; Pass the windows width to the function
	mov	esi,[WINDOW_HEIGHT]			; Pass the windows height to the function
	lea	rdx,[title]				; Move the title pointer to the function
	call	winfb_open				; Call the winfb_open function
	test	rax,rax					; Check if the function failed
	jz	.windowOpenFail				; Execute the window opent fail function if the function did not execute properly
	mov	[handle],rax				; Move the output to handle

	; Get the pointer to the pixel buffer
	call	_fetchPixelBuffer			; Call the fetch pixel buffer function
.main:
	; get the poll data of the window
	mov	rdi,[handle]				; Move the window handle function to rdi
	lea	rsi,[eventCode]				; Pass the event code to the winfb poll function
	call	winfb_poll				; Call the winfb poll function

	; Handle events here
	cmp	eax,EVENT_QUIT				; Check if the user pressed on the x button
	je	.cleanup				; If the user pressed on the x button, clean up the program
	cmp	eax,EVENT_KEY				; Check if the user pressed a button
	jne	.main					; If the user didin't pressed a button, loop back
	cmp	qword [eventCode],X11_KEY_SIM_ESCAPE_KEY; Check if the user pressed escape
	je	.cleanup				; If the user pressed escape, close the window
	cmp	eax,EVENT_RESIZE			; Check if the user resized the window
	je	_updateWindowSize

	jmp	.main					; If the user did not pressed on x then go to the main loop

.windowOpenFail:
	push	52					; Push the number of bytes in the error message to the print function
	push	error1					; Push the pointer to the string to the print function
	call	_print					; Call the print function
	add	rsp,16					; Remove the two values from the stack
	mov	rax,1					; Move the new exit code to rax
	mov	[exitCode],rax				; Move the exit code to the exit code variable
	call	_exit					; Exit the program

.cleanup:
	mov	rdi,[handle]
	call	winfb_close
	xor	rax,rax
	mov	[exitCode],rax
	call	_exit

_exit:
	mov	edi,[exitCode]	; Move the exit code to the destination register
	mov	eax,60		; Set kernel function to terminate program
	syscall			; Call the kernel

; fetchPixelBuffer(handle)
; postconditions:
;	pixels pointer points to new pixel buffer
_fetchPixelBuffer:
	; Setup the stack frame
	push	rbp
	mov	rbp,rsp

	; Get the pointer to the pixel buffer
	mov	rdi,[handle]		; Fetch the window pointer from the parameters
	call	winfb_pixels		; Call the winfb_pixels function
	test	rax,rax			; Test the output of the test function
	jz	.pixelBufferFetchFail	; If fetching the pixel buffer failed, execute the pixel buffer fetch fail block
	mov	[pixels],rax		; Move the pointer to the pixels variable
	pop	rbp
	ret
.pixelBufferFetchFail:
	push	50			; Push the number of bytes of the error message into the print function
	push	error2			; Push the pointer to the error2 string to the print function
	call	_print			; Call the print function
	add	rsp,16			; Remove the parameters from the stack
	mov	rdi,[handle]		; Move the handle code into the destination register
	call	winfb_close		; Call the winfb_close function
	mov	qword [exitCode],2
	call	_exit			; Exit the program

; updateWindowSize()
; Updates the windows dimensions
; Pre-conditions:
;	NA
; Post-conditions:
;	rdi,rax are destroyed
_updateWindowSize:
	; Update the width
	mov	rdi,[handle]
	call	winfb_width
	mov	[WINDOW_WIDTH],rax

	; Update the height
	mov	rdi,[handle]
	call	winfb_height
	mov	[WINDOW_HEIGHT],rax

	; Update the pixel buffer
	push	[handle]
	call	_fetchPixelBuffer
	add	rsp,8
	ret
