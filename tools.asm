default rel

section .text
; _print(int stringSize, *char string)
; Prints a message to the terminal screen
; Pre-conditions:
;	stringSize, contains the size in bytes of the string
;	string, a pointer to the string to be printed.
; Post-conditions:
;	rsi,rdi,rdx are destroyed
_print:
	mov	rax,1		; Set the function as print
	mov	rsi,[rsp+8]	; Move the pointer to the source register
	mov	rdi,1		; Pass one (terminal) to the destination register
	mov	rdx,[rsp+16]	; Pass the string size to rdx
	syscall			; Call the kernel
	ret			; Return the function
