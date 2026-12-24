default	rel

; external functions go here
extern winfb_open
extern winfb_pixels
extern winfb_present
extern winfb_poll
extern winfb_close

; Extra files go here
%include tools.asm

; Program constant variables go here
%define WINDOW_WIDTH		640
%define WINDOW_HEIGHT		480
%define EVENT_QUIT		1
%define	EVENT_KEY		2
%define X11_KEY_SIM_ESCAPE_KEY	0xff1b

section	.rodata
title	db	"Chess game",0
error1	db	"An error occured while trying to create the window",10,0
error2	db	"An error occured while fetching the pixel buffer",10,0

section .bss
handle		resq	1	; Contains the output of winfb_open
pixels		resq	1	; Pointer to the pixel buffer
eventCode	resq	1	; Stores the event code
frame		resd	1	; 4 byte animation frame counter
exitCode	resq	1	; Exit code of the program

section	.text
global	_start

_start:
	and	rsp,-16			; Remove 16 from the stack pointer so as to include important data

	; Open a gui window
	mov	edi,WINDOW_WIDTH	; Pass the windows width to the function
	mov	esi,WINDOW_HEIGHT	; Pass the windows height to the function
	lea	rdx,[title]		; Move the title pointer to the function
	call	winfb_open		; Call the winfb_open function
	test	rax,rax			; Check if the function failed
	jz	.windowOpenFail		; Execute the window opent fail function if the function did not execute properly
	mov	[handle],rax		; Move the output to handle

	; Get the pointer to the pixel buffer
	mov	rdi,rax			; Move the output of the winfb function to rdi
	call	winfb_pixels		; Call the winfb_pixels function
	test	rax,rax			; Test the output of the test function
	jz	.pixelBufferFetchFail	; If fetching the pixel buffer failed, execute the pixel buffer fetch fail block
	mov	[pixels],rax		; Move the pointer to the pixels variable

.pixelBufferFetchFail:
	push	50			; Push the number of bytes of the error message into the print function
	push	error2			; Push the pointer to the error2 string to the print function
	call	_print			; Call the print function
	add	rsp,16			; Remove the parameters from the stack
	mov	rdi,[handle]		; Move the handle code into the destination register
	call	winfb_close		; Call the winfb_close function
	mov	rax,2			; Move the exit code into rax
	mov	[exitCode],rax		; Move the exit code into the exit code variable
	call	_exit			; Exit the program


.windowOpenFail:
	push	52			; Push the number of bytes in the error message to the print function
	push	error1			; Push the pointer to the string to the print function
	call	_print			; Call the print function
	add	rsp,16			; Remove the two values from the stack
	mov	rax,1			; Move the new exit code to rax
	mov	[exitCode],rax		; Move the exit code to the exit code variable
	call	_exit			; Exit the program

_exit:
	mov	edi,[exitCode]	; Move the exit code to the destination register
	mov	eax,60		; Set kernel function to terminate program
	sycall			; Call the kernel
